from __future__ import annotations

from datetime import datetime, timezone

from sqlalchemy import create_engine, event
from sqlalchemy.orm import DeclarativeBase, sessionmaker

from .core.config import settings


class Base(DeclarativeBase):
    pass


engine = create_engine(
    settings.database_url,
    connect_args={"check_same_thread": False} if settings.database_url.startswith("sqlite") else {},
    pool_pre_ping=True,
)


if settings.database_url.startswith("sqlite"):
    @event.listens_for(engine, "connect")
    def _enable_sqlite_foreign_keys(dbapi_connection, _connection_record):
        cursor = dbapi_connection.cursor()
        cursor.execute("PRAGMA foreign_keys=ON")
        cursor.execute("PRAGMA journal_mode=WAL")
        cursor.close()


SessionLocal = sessionmaker(bind=engine, autoflush=False, autocommit=False, expire_on_commit=False)


def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


def utcnow() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def init_db() -> None:
    from . import models  # noqa: F401
    from .services.room_styles import seed_room_templates

    Base.metadata.create_all(bind=engine)
    with SessionLocal() as db:
        seed_room_templates(db)
        stale = db.query(models.Task).filter(models.Task.status.in_(["queued", "running"]))
        for task in stale.all():
            task.status = "failed"
            task.error = "服务重启导致任务中断，请点击重试。"
            task.finished_at = utcnow()
            exhibition = db.get(models.Exhibition, task.exhibition_id)
            if exhibition and exhibition.status == "analyzing":
                exhibition.status = "failed"
        db.commit()
