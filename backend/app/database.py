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


def _ensure_sqlite_columns(engine) -> None:
    """Lightweight migration for SQLite: add columns that older databases lack.

    ``create_all`` only creates missing tables, never missing columns on an
    existing table, so upgrades like the plaza fields are applied here.
    """
    if not str(engine.url).startswith("sqlite"):
        return
    from sqlalchemy import inspect, text

    inspector = inspect(engine)
    wanted: dict[str, dict[str, str]] = {
        "exhibitions": {
            "is_public": "ALTER TABLE exhibitions ADD COLUMN is_public BOOLEAN NOT NULL DEFAULT 0",
            "owner_id": "ALTER TABLE exhibitions ADD COLUMN owner_id VARCHAR(32) REFERENCES users (id)",
        }
    }
    with engine.begin() as connection:
        for table, columns in wanted.items():
            existing = {column["name"] for column in inspector.get_columns(table)}
            for name, ddl in columns.items():
                if name not in existing:
                    connection.execute(text(ddl))


def init_db() -> None:
    from . import models  # noqa: F401
    from .services.room_styles import seed_room_templates

    Base.metadata.create_all(bind=engine)
    _ensure_sqlite_columns(engine)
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
