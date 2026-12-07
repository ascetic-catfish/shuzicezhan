from __future__ import annotations

import asyncio
from typing import Awaitable, Callable

from sqlalchemy.orm import Session

from ..database import SessionLocal, utcnow
from ..models import Exhibition, Task
from .curation_plan import plan_exhibition
from .staged_curation import analyze_exhibition


_running: set[asyncio.Task] = set()


def create_task(db: Session, exhibition_id: str, task_type: str = "staged_analysis") -> Task:
    task = Task(exhibition_id=exhibition_id, task_type=task_type, status="queued", progress=0, stage="排队中")
    db.add(task)
    db.commit()
    db.refresh(task)
    return task


def launch_task(task_id: str) -> None:
    job = asyncio.create_task(_run_task(task_id))
    _running.add(job)
    job.add_done_callback(_running.discard)


async def _run_task(task_id: str) -> None:
    with SessionLocal() as db:
        task = db.get(Task, task_id)
        if not task:
            return
        task.status = "running"
        task.stage = "启动策展引擎"
        task.started_at = utcnow()
        task.progress = 2
        db.commit()

        async def progress(value: int, stage: str, message: str = "") -> None:
            task.progress = max(0, min(100, value))
            task.stage = stage
            task.message = message
            db.commit()

        try:
            if task.task_type == "curation_plan":
                await progress(6, "读取展品与场馆", "正在核对展品清单和展厅几何")
                exhibition = db.get(Exhibition, task.exhibition_id)
                if exhibition is None:
                    raise ValueError("展览不存在")
                await progress(24, "划分主题", "正在从素材里提炼主题与故事线")
                plan = await plan_exhibition(db, exhibition, exhibition.room_style or "museum")
                await progress(88, "落位展厅", "正在计算每件展品的陈列位置")
                message = (
                    f"已规划 {plan.get('themes') and len(plan['themes']) or 0} 个主题、"
                    f"{len(plan.get('placements') or [])} 个陈列位"
                )
                task.status = "succeeded"
                task.progress = 100
                task.stage = "规划完成"
                task.message = message
                task.result_json = {
                    "themes": len(plan.get("themes") or []),
                    "placements": len(plan.get("placements") or []),
                    "venue": plan.get("venue"),
                }
                task.finished_at = utcnow()
                db.commit()
                return
            if task.task_type != "staged_analysis":
                raise ValueError("旧版策展任务已弃用，请重新使用分步策展流程")
            result = await analyze_exhibition(db, task.exhibition_id, task, progress)
            message = f"已识别 {result.get('exhibit_count', 0)} 件展品，等待校对"
            task.status = "succeeded"
            task.progress = 100
            task.stage = "识别完成"
            task.message = message
            task.result_json = result
            task.finished_at = utcnow()
            db.commit()
        except Exception as exc:  # noqa: BLE001
            db.rollback()
            task = db.get(Task, task_id)
            if task:
                task.status = "failed"
                task.stage = "生成失败"
                task.error = f"{type(exc).__name__}: {exc}"
                task.finished_at = utcnow()
                exhibition = db.get(Exhibition, task.exhibition_id)
                if exhibition and task.task_type == "staged_analysis":
                    exhibition.status = "failed"
                    exhibition.updated_at = utcnow()
                db.commit()


def reset_and_launch(db: Session, task: Task) -> None:
    task.status = "queued"
    task.progress = 0
    task.stage = "等待重试"
    task.error = ""
    task.result_json = None
    task.started_at = None
    task.finished_at = None
    db.commit()
    launch_task(task.id)
