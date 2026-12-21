"""模型库一键智能关联。

场景：用户在第二步校对页的「3D 模型库」批量上传模型后，需要逐件手动关联到
展品。这里提供一个 AI 一键关联入口：

- 匹配范围：展览内「未关联到任何展品」的 3D 模型 ×「还没有模型」的展品，
  一对一配对，不会抢走已关联的模型。
- 匹配依据（按用户要求保持简单直接）：把未关联展品的名字/简介/封面图和
  未关联模型的文件名一次性发给大模型识别，AI 返回配对结果后系统落库。
  展品封面图按展品编号顺序附图，模型以文件名为准（模型本身没有服务端
  缩略图）。
- 兜底：先跑本地名称规则（文件名与标题精确/包含/相似的高置信度匹配），
  剩余的交 AI；AI 失败或返回模拟结果时保留规则匹配并提示。AI 的返回做
  宽容解析（兼容多种键名/直接给名字的写法），并写日志便于排查。

绑定关系的唯一事实来源仍是 ``exhibit.model_asset_id``（与展品抽屉里的手动
关联一致），``asset.exhibit_id`` 只同步素材集归属。
"""

from __future__ import annotations

import asyncio
import logging
import re
from difflib import SequenceMatcher
from pathlib import Path
from typing import Any

from sqlalchemy.orm import Session

from ..core.config import UPLOAD_DIR, settings
from ..database import utcnow
from ..models import Asset, Exhibit
from .ai.registry import get_llm

logger = logging.getLogger(__name__)

MAX_TEXT = 140
MAX_IMAGES = 24
# 规则匹配的最低相似度；低于它不视为同一件东西。
_RULE_RATIO = 0.72


def _clean(text: Any, limit: int = MAX_TEXT) -> str:
    return re.sub(r"\s+", " ", str(text or "")).strip()[:limit]


def _norm(value: Any) -> str:
    """小写并去掉空白/符号，用于名称比较。"""
    return re.sub(r"[\s\W_]+", "", str(value or "").lower())


def _collect(db: Session, exhibition: Exhibition) -> tuple[list[Asset], list[Exhibit]]:
    """未关联的模型 + 没有模型的展品。绑定事实来源是 exhibit.model_asset_id。"""
    exhibits = (
        db.query(Exhibit)
        .filter(Exhibit.exhibition_id == exhibition.id)
        .order_by(Exhibit.display_order)
        .all()
    )
    assets = (
        db.query(Asset)
        .filter(Asset.exhibition_id == exhibition.id, Asset.asset_type == "model")
        .all()
    )
    held_ids = {item.model_asset_id for item in exhibits if item.model_asset_id}
    free_models = [item for item in assets if item.id not in held_ids]
    free_exhibits = [item for item in exhibits if not item.model_asset_id]
    return free_models, free_exhibits


def _model_label(asset: Asset) -> str:
    stem = Path(asset.original_name or "").stem
    return _clean(stem, 80) or _clean(asset.original_name, 80)


def _rule_pairs(models: list[Asset], exhibits: list[Exhibit]) -> tuple[dict[str, str], set[str]]:
    """高置信度名称匹配：完全相等 > 互相包含 > 相似度达标。"""
    pairs: dict[str, str] = {}
    used_exhibits: set[str] = set()
    for model in models:
        stem = _norm(_model_label(model))
        if not stem:
            continue
        best: Exhibit | None = None
        best_ratio = 0.0
        for exhibit in exhibits:
            if exhibit.id in used_exhibits:
                continue
            title = _norm(exhibit.title)
            if not title:
                continue
            if stem == title:
                ratio = 1.0
            elif stem in title or title in stem:
                ratio = 0.85
            else:
                ratio = SequenceMatcher(None, stem, title).ratio()
                if ratio < _RULE_RATIO:
                    continue
            if ratio > best_ratio:
                best, best_ratio = exhibit, ratio
        if best is not None:
            pairs[model.id] = best.id
            used_exhibits.add(best.id)
    return pairs, used_exhibits


def _covers_for(db: Session, exhibits: list[Exhibit]) -> dict[str, Asset]:
    """展品封面素材（必须是本展览内的图片文件）。"""
    covers: dict[str, Asset] = {}
    for exhibit in exhibits:
        if not exhibit.cover_asset_id:
            continue
        cover = db.get(Asset, exhibit.cover_asset_id)
        if (
            cover
            and cover.exhibition_id == exhibit.exhibition_id
            and cover.asset_type == "image"
        ):
            covers[exhibit.id] = cover
    return covers


def _first_label(value: Any) -> str:
    """从 AI 返回值里提取编号标签，兼容 'M1'、'm1'、'M1：xxx'、'模型M1' 等写法。"""
    text = str(value or "").strip().upper()
    match = re.search(r"\b([ME]\s*\d{1,3})\b", text)
    if match:
        return re.sub(r"\s+", "", match.group(1))
    return text


async def _chat_with_retry(system: str, user: str, images: list[str]) -> dict:
    last_error: Exception | None = None
    for attempt in range(2):
        try:
            return await get_llm().chat_json(system, user, images=images or None)
        except Exception as exc:  # noqa: BLE001
            last_error = exc
            if attempt == 0:
                await asyncio.sleep(1.5)
    raise last_error if last_error else RuntimeError("AI 调用失败")


async def _llm_pairs(
    models: list[Asset],
    exhibits: list[Exhibit],
    covers: dict[str, Asset],
) -> tuple[dict[str, str], str]:
    """把未关联展品（名字/简介/封面图）与未关联模型（文件名）发给 AI 识别配对。

    返回 (pairs, note)。note 是给用户的说明（失败/降级原因），成功为空串。
    """
    exhibit_lines: list[str] = []
    image_paths: list[str] = []
    for index, exhibit in enumerate(exhibits, start=1):
        description = _clean(exhibit.user_description or exhibit.introduction, 110)
        line = f"E{index}｜展品：{exhibit.title}｜类别：{exhibit.category or '未知'}"
        if description:
            line += f"｜简介：{description}"
        cover = covers.get(exhibit.id)
        if cover is not None and len(image_paths) < MAX_IMAGES:
            image_paths.append(str(UPLOAD_DIR / Path(cover.relative_path).name))
            line += f"｜封面见附图{len(image_paths)}"
        exhibit_lines.append(line)

    model_lines = [
        f"M{index}｜模型文件名：{_model_label(model)}"
        for index, model in enumerate(models, start=1)
    ]

    system = (
        "你是博物馆数字策展助理。给你一批未关联展品（编号E，含名称/类别/简介，"
        "部分带封面附图，附图按展品行里标注的附图编号顺序排列）和一批未关联的"
        "3D 模型（编号M，以文件名标识，文件名可能是中文名、拼音、英文名或简称）。"
        "请把模型与展品一对一配对。判定要求："
        "1) 尽量为每个模型找出最对应的展品：展品名与文件名同名/同义/译名/别称，"
        "或文件名描述的器型、纹饰、釉色、人物、题材与展品名称或封面图明显一致；"
        "2) 封面图与文件名指向同一类物件即可配对，不要吹毛求疵；"
        "3) 每个模型最多配一件展品，每件展品最多收一个模型；"
        "4) 只有确实找不到任何对应的模型才留在 unmatched。"
        '只输出 JSON：{"pairs": [{"model": "M1", "exhibit": "E2"}], '
        '"unmatched": ["M8"]}'
    )
    user = (
        f"未关联展品（共 {len(exhibits)} 件）：\n"
        + "\n".join(exhibit_lines)
        + f"\n\n未关联模型（共 {len(models)} 个）：\n"
        + "\n".join(model_lines)
        + "\n\n请输出配对 JSON。"
    )

    try:
        result = await _chat_with_retry(system, user, image_paths)
    except Exception as exc:  # noqa: BLE001
        logger.warning("auto-assign AI call failed: %s: %s", type(exc).__name__, exc)
        return {}, f"AI 识别调用失败（{type(exc).__name__}），已保留名称规则匹配结果。"

    logger.info("auto-assign AI raw response: %s", str(result)[:2000])

    if not isinstance(result, dict):
        return {}, "AI 识别返回格式异常，已保留名称规则匹配结果。"
    if result.get("mock") and settings.llm_live_ready:
        return {}, "AI 识别返回了模拟结果，已保留名称规则匹配结果。"

    # 标签 → id，另建名字索引，兼容 AI 直接返回名称而不是编号的写法。
    label_map: dict[str, str] = {}
    exhibit_by_name: dict[str, str] = {}
    model_by_name: dict[str, str] = {}
    for index, exhibit in enumerate(exhibits, start=1):
        label_map[f"E{index}"] = exhibit.id
        exhibit_by_name[_norm(exhibit.title)] = exhibit.id
    for index, model in enumerate(models, start=1):
        label_map[f"M{index}"] = model.id
        model_by_name[_norm(_model_label(model))] = model.id

    def resolve_model(value: Any) -> str | None:
        label = _first_label(value)
        if label.startswith("M") and label in label_map:
            return label_map[label]
        return model_by_name.get(_norm(str(value or "")))

    def resolve_exhibit(value: Any) -> str | None:
        label = _first_label(value)
        if label in label_map and label.startswith("E"):
            return label_map[label]
        return exhibit_by_name.get(_norm(str(value or "")))

    raw_pairs: list[Any] = []
    for key in ("pairs", "matches", "assignments", "配对", "results", "data"):
        value = result.get(key)
        if isinstance(value, list) and value:
            raw_pairs = value
            break
    if not raw_pairs and result:
        # 兼容 {"M1": "E2"} 的字典写法。
        raw_pairs = [
            {"model": k, "exhibit": v}
            for k, v in result.items()
            if isinstance(k, str)
            and _first_label(k).startswith("M")
            and isinstance(v, str)
            and _first_label(v).startswith("E")
        ]

    pairs: dict[str, str] = {}
    used_models: set[str] = set()
    used_exhibits: set[str] = set()
    skipped = 0
    for item in raw_pairs:
        if isinstance(item, dict):
            model_value = item.get("model") or item.get("模型") or item.get("m")
            exhibit_value = item.get("exhibit") or item.get("展品") or item.get("e")
        elif isinstance(item, (list, tuple)) and len(item) >= 2:
            model_value, exhibit_value = item[0], item[1]
        else:
            skipped += 1
            continue
        model_id = resolve_model(model_value)
        exhibit_id = resolve_exhibit(exhibit_value)
        if not model_id or not exhibit_id:
            skipped += 1
            continue
        if model_id in used_models or exhibit_id in used_exhibits:
            skipped += 1
            continue
        pairs[model_id] = exhibit_id
        used_models.add(model_id)
        used_exhibits.add(exhibit_id)

    note = "" if not skipped else f"AI 返回中有 {skipped} 条无法识别/冲突的配对已忽略。"
    if not pairs and not skipped:
        note = "AI 没有给出有效配对（返回格式可能不符），已保留名称规则匹配结果。"
    return pairs, note


async def auto_assign_models(db: Session, exhibition: Exhibition) -> dict:
    free_models, free_exhibits = _collect(db, exhibition)
    unmatched_model_names = [_model_label(item) for item in free_models]
    unmatched_exhibit_titles = [item.title for item in free_exhibits]

    if not free_models and not free_exhibits:
        return {
            "assigned": [],
            "unmatched_models": [],
            "unmatched_exhibits": [],
            "messages": ["没有待关联的模型，也没有缺模型的展品，一切已就绪。"],
        }
    if not free_models or not free_exhibits:
        side = "展品" if not free_models else "模型"
        return {
            "assigned": [],
            "unmatched_models": unmatched_model_names,
            "unmatched_exhibits": unmatched_exhibit_titles,
            "messages": [f"没有可配对的另一侧：缺未关联的{side}。"],
        }

    messages: list[str] = []
    # 第一轮：本地名称规则（高置信度）。
    pairs, used_exhibits = _rule_pairs(free_models, free_exhibits)
    if pairs:
        messages.append(f"名称规则匹配 {len(pairs)} 对。")

    # 第二轮：剩余的交给大模型。
    remaining_models = [item for item in free_models if item.id not in pairs]
    remaining_exhibits = [item for item in free_exhibits if item.id not in used_exhibits]
    if remaining_models and remaining_exhibits:
        ai_pairs, note = await _llm_pairs(
            remaining_models, remaining_exhibits, _covers_for(db, remaining_exhibits)
        )
        if note:
            messages.append(note)
        if ai_pairs:
            messages.append(f"AI 补充匹配 {len(ai_pairs)} 对。")
            pairs.update(ai_pairs)

    if not pairs:
        return {
            "assigned": [],
            "unmatched_models": unmatched_model_names,
            "unmatched_exhibits": unmatched_exhibit_titles,
            "messages": messages + ["没有足够把握的配对，未做任何关联；请手动逐件关联。"],
        }

    model_map = {item.id: item for item in free_models}
    exhibit_map = {item.id: item for item in free_exhibits}
    assigned: list[dict[str, str]] = []
    for model_id, exhibit_id in pairs.items():
        model = model_map[model_id]
        exhibit = exhibit_map[exhibit_id]
        exhibit.model_asset_id = model.id
        model.exhibit_id = exhibit.id
        exhibit.updated_at = utcnow()
        assigned.append(
            {
                "model_id": model.id,
                "model_name": model.original_name,
                "exhibit_id": exhibit.id,
                "exhibit_title": exhibit.title,
            }
        )
    exhibition.updated_at = utcnow()
    db.commit()

    return {
        "assigned": assigned,
        "unmatched_models": [_model_label(item) for item in free_models if item.id not in pairs],
        "unmatched_exhibits": [
            item.title for item in free_exhibits if item.id not in set(pairs.values())
        ],
        "messages": messages,
    }
