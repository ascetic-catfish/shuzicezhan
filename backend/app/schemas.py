from __future__ import annotations

from pydantic import BaseModel, Field


class ExhibitionCreate(BaseModel):
    title: str = Field(default="未命名展览", max_length=180)
    mode: str = Field(default="personal", pattern="^(personal|professional)$")
    theme: str = ""
    target_audience: str = "公众"
    visual_style: str = "museum"
    target_exhibit_count: int | None = Field(default=None, ge=1, le=60)
    description: str = ""
    flow: str = Field(default="staged", pattern="^(classic|staged)$")


class ExhibitionUpdate(BaseModel):
    title: str | None = None
    theme: str | None = None
    target_audience: str | None = None
    visual_style: str | None = None
    target_exhibit_count: int | None = Field(default=None, ge=1, le=60)
    description: str | None = None
    curatorial_statement: str | None = None
    room_style: str | None = None
    status: str | None = None


class ExhibitUpdate(BaseModel):
    title: str | None = None
    category: str | None = None
    user_description: str | None = None
    introduction: str | None = None
    detailed_description: str | None = None
    historical_background: str | None = None
    display_order: int | None = None
    cover_asset_id: str | None = None
    model_asset_id: str | None = None


class ExhibitCreate(BaseModel):
    title: str = "未命名展品"
    category: str = "其他"
    user_description: str = ""
    introduction: str = ""
    detailed_description: str = ""
    historical_background: str = ""


class StyleUpdate(BaseModel):
    room_style: str = Field(pattern="^(museum|minimal|chinese|tech|gallery|campus)$")


class ImportPayload(BaseModel):
    payload: dict


class RegenerateRequest(BaseModel):
    scope: str = Field(default="text", pattern="^(text|research|image|model|all)$")


class ModelGenerateRequest(BaseModel):
    asset_id: str | None = None


class ImageSearchRequest(BaseModel):
    batch: int = Field(default=0, ge=0, le=20)


class ImageAttachRequest(BaseModel):
    candidate_id: str = Field(min_length=1, max_length=40)


class PublishRequest(BaseModel):
    room_style: str = Field(pattern="^(museum|minimal|chinese|tech|gallery|campus)$")


class ReorderPayload(BaseModel):
    exhibit_ids: list[str]


class NarratorMessage(BaseModel):
    role: str = Field(pattern="^(user|assistant)$")
    content: str = Field(min_length=1, max_length=2000)


class NarratorChatRequest(BaseModel):
    exhibit_id: str | None = None
    messages: list[NarratorMessage] = Field(default_factory=list, max_length=24)


class RegisterIn(BaseModel):
    nickname: str = Field(min_length=1, max_length=40)
    password: str = Field(min_length=6, max_length=128)


class LoginIn(BaseModel):
    nickname: str = Field(min_length=1, max_length=40)
    password: str = Field(min_length=1, max_length=128)


class UserPublic(BaseModel):
    id: str
    nickname: str
    created_at: str | None = None


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserPublic


class VisibilityRequest(BaseModel):
    is_public: bool
