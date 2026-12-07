from __future__ import annotations

import uuid
from datetime import datetime

from sqlalchemy import Boolean, DateTime, Float, ForeignKey, Integer, JSON, String, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from .database import Base, utcnow


def new_id() -> str:
    return uuid.uuid4().hex


class User(Base):
    __tablename__ = "users"

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    nickname: Mapped[str] = mapped_column(String(40), unique=True)
    password_hash: Mapped[str] = mapped_column(String(255), default="")
    created_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow)


class Exhibition(Base):
    __tablename__ = "exhibitions"

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    title: Mapped[str] = mapped_column(String(180), default="未命名展览")
    mode: Mapped[str] = mapped_column(String(20), default="personal")
    theme: Mapped[str] = mapped_column(Text, default="")
    target_audience: Mapped[str] = mapped_column(String(180), default="公众")
    visual_style: Mapped[str] = mapped_column(String(40), default="museum")
    target_exhibit_count: Mapped[int] = mapped_column(Integer, default=10)
    description: Mapped[str] = mapped_column(Text, default="")
    curatorial_statement: Mapped[str] = mapped_column(Text, default="")
    status: Mapped[str] = mapped_column(String(30), default="draft")
    ai_mode: Mapped[str] = mapped_column(String(20), default="mock")
    room_style: Mapped[str] = mapped_column(String(40), default="museum")
    cover_asset_id: Mapped[str | None] = mapped_column(String(32), nullable=True)
    summary: Mapped[str] = mapped_column(Text, default="")
    generation_notes: Mapped[dict | None] = mapped_column(JSON, nullable=True)
    # 广场可见性：is_public 为 True 时出现在广场列表；owner_id 指向创建者账号。
    is_public: Mapped[bool] = mapped_column(Boolean, default=False)
    owner_id: Mapped[str | None] = mapped_column(
        ForeignKey("users.id", ondelete="SET NULL"), nullable=True, index=True
    )
    created_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow, onupdate=utcnow)

    exhibits: Mapped[list["Exhibit"]] = relationship(
        back_populates="exhibition", cascade="all, delete-orphan", order_by="Exhibit.display_order"
    )
    assets: Mapped[list["Asset"]] = relationship(back_populates="exhibition", cascade="all, delete-orphan")
    sections: Mapped[list["ExhibitionSection"]] = relationship(
        back_populates="exhibition", cascade="all, delete-orphan", order_by="ExhibitionSection.display_order"
    )
    sources: Mapped[list["Source"]] = relationship(back_populates="exhibition", cascade="all, delete-orphan")
    tasks: Mapped[list["Task"]] = relationship(back_populates="exhibition", cascade="all, delete-orphan")


class Exhibit(Base):
    __tablename__ = "exhibits"

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    exhibition_id: Mapped[str] = mapped_column(ForeignKey("exhibitions.id", ondelete="CASCADE"), index=True)
    title: Mapped[str] = mapped_column(String(180), default="未命名展品")
    category: Mapped[str] = mapped_column(String(100), default="其他")
    user_description: Mapped[str] = mapped_column(Text, default="")
    original_metadata: Mapped[dict | None] = mapped_column(JSON, nullable=True)
    verified_metadata: Mapped[dict | None] = mapped_column(JSON, nullable=True)
    introduction: Mapped[str] = mapped_column(Text, default="")
    detailed_description: Mapped[str] = mapped_column(Text, default="")
    historical_background: Mapped[str] = mapped_column(Text, default="")
    verification_status: Mapped[str] = mapped_column(String(30), default="unverified")
    display_order: Mapped[int] = mapped_column(Integer, default=0)
    cover_asset_id: Mapped[str | None] = mapped_column(String(32), nullable=True)
    model_asset_id: Mapped[str | None] = mapped_column(String(32), nullable=True)
    status: Mapped[str] = mapped_column(String(30), default="ready")
    created_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow, onupdate=utcnow)

    exhibition: Mapped["Exhibition"] = relationship(back_populates="exhibits")
    assets: Mapped[list["Asset"]] = relationship(back_populates="exhibit")
    evidence: Mapped[list["Evidence"]] = relationship(back_populates="exhibit", cascade="all, delete-orphan")


class Asset(Base):
    __tablename__ = "assets"

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    exhibition_id: Mapped[str] = mapped_column(ForeignKey("exhibitions.id", ondelete="CASCADE"), index=True)
    exhibit_id: Mapped[str | None] = mapped_column(ForeignKey("exhibits.id", ondelete="SET NULL"), nullable=True)
    asset_type: Mapped[str] = mapped_column(String(30), default="other")
    original_name: Mapped[str] = mapped_column(String(255), default="")
    stored_name: Mapped[str] = mapped_column(String(255), default="")
    relative_path: Mapped[str] = mapped_column(String(500), default="")
    mime_type: Mapped[str] = mapped_column(String(120), default="application/octet-stream")
    size_bytes: Mapped[int] = mapped_column(Integer, default=0)
    source_type: Mapped[str] = mapped_column(String(40), default="user_upload")
    source_url: Mapped[str] = mapped_column(Text, default="")
    creator: Mapped[str] = mapped_column(String(180), default="")
    institution: Mapped[str] = mapped_column(String(180), default="")
    license: Mapped[str] = mapped_column(String(180), default="")
    attribution: Mapped[str] = mapped_column(Text, default="")
    is_ai_generated: Mapped[bool] = mapped_column(Boolean, default=False)
    is_ai_reconstruction: Mapped[bool] = mapped_column(Boolean, default=False)
    generation_model: Mapped[str] = mapped_column(String(120), default="")
    metadata_json: Mapped[dict | None] = mapped_column(JSON, nullable=True)
    sort_order: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow)

    exhibition: Mapped["Exhibition"] = relationship(back_populates="assets")
    exhibit: Mapped["Exhibit | None"] = relationship(back_populates="assets")


class Source(Base):
    __tablename__ = "sources"

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    exhibition_id: Mapped[str] = mapped_column(ForeignKey("exhibitions.id", ondelete="CASCADE"), index=True)
    exhibit_id: Mapped[str | None] = mapped_column(String(32), nullable=True)
    title: Mapped[str] = mapped_column(String(255), default="")
    url: Mapped[str] = mapped_column(Text, default="")
    institution: Mapped[str] = mapped_column(String(180), default="")
    source_type: Mapped[str] = mapped_column(String(50), default="user_material")
    excerpt: Mapped[str] = mapped_column(Text, default="")
    reliability: Mapped[str] = mapped_column(String(30), default="unverified")
    accessed_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow)

    exhibition: Mapped["Exhibition"] = relationship(back_populates="sources")


class Evidence(Base):
    __tablename__ = "evidence"

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    exhibit_id: Mapped[str] = mapped_column(ForeignKey("exhibits.id", ondelete="CASCADE"), index=True)
    fact_field: Mapped[str] = mapped_column(String(80), default="title")
    original_value: Mapped[str] = mapped_column(Text, default="")
    verified_value: Mapped[str] = mapped_column(Text, default="")
    source_id: Mapped[str | None] = mapped_column(String(32), nullable=True)
    excerpt: Mapped[str] = mapped_column(Text, default="")
    status: Mapped[str] = mapped_column(String(30), default="unverified")
    has_conflict: Mapped[bool] = mapped_column(Boolean, default=False)
    checked_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow)

    exhibit: Mapped["Exhibit"] = relationship(back_populates="evidence")


class ExhibitionSection(Base):
    __tablename__ = "exhibition_sections"

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    exhibition_id: Mapped[str] = mapped_column(ForeignKey("exhibitions.id", ondelete="CASCADE"), index=True)
    title: Mapped[str] = mapped_column(String(180), default="展区")
    description: Mapped[str] = mapped_column(Text, default="")
    display_order: Mapped[int] = mapped_column(Integer, default=0)
    color: Mapped[str] = mapped_column(String(30), default="#b9713f")

    exhibition: Mapped["Exhibition"] = relationship(back_populates="sections")


class RoomTemplate(Base):
    __tablename__ = "room_templates"

    id: Mapped[str] = mapped_column(String(40), primary_key=True)
    name: Mapped[str] = mapped_column(String(80))
    description: Mapped[str] = mapped_column(Text, default="")
    config_json: Mapped[dict | None] = mapped_column(JSON, nullable=True)
    preview_color: Mapped[str] = mapped_column(String(30), default="#b9713f")
    is_builtin: Mapped[bool] = mapped_column(Boolean, default=True)


class Task(Base):
    __tablename__ = "tasks"

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    exhibition_id: Mapped[str] = mapped_column(ForeignKey("exhibitions.id", ondelete="CASCADE"), index=True)
    task_type: Mapped[str] = mapped_column(String(50), default="curation")
    status: Mapped[str] = mapped_column(String(30), default="queued")
    progress: Mapped[int] = mapped_column(Integer, default=0)
    stage: Mapped[str] = mapped_column(String(120), default="等待开始")
    message: Mapped[str] = mapped_column(Text, default="")
    error: Mapped[str] = mapped_column(Text, default="")
    result_json: Mapped[dict | None] = mapped_column(JSON, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow)
    started_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    finished_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)

    exhibition: Mapped["Exhibition"] = relationship(back_populates="tasks")


class GenerationRecord(Base):
    __tablename__ = "generation_records"

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    exhibition_id: Mapped[str] = mapped_column(ForeignKey("exhibitions.id", ondelete="CASCADE"), index=True)
    exhibit_id: Mapped[str | None] = mapped_column(String(32), nullable=True)
    kind: Mapped[str] = mapped_column(String(40), default="text")
    provider: Mapped[str] = mapped_column(String(60), default="mock")
    model: Mapped[str] = mapped_column(String(120), default="deterministic-mock")
    prompt: Mapped[str] = mapped_column(Text, default="")
    result_json: Mapped[dict | None] = mapped_column(JSON, nullable=True)
    status: Mapped[str] = mapped_column(String(30), default="succeeded")
    created_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow)
