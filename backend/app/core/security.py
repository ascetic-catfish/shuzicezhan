"""Password hashing and token helpers for user accounts.

Passwords use PBKDF2-HMAC-SHA256 from the Python standard library; tokens are
HS256 JWTs issued with PyJWT. The signing secret can be pinned via the
``SECRET_KEY`` environment variable; when it is not configured, a strong
secret is generated once and persisted under the data directory so tokens
survive restarts without requiring any manual configuration.
"""

from __future__ import annotations

import hashlib
import hmac
import secrets
from datetime import datetime, timedelta, timezone

import jwt

from .config import DATA_DIR, settings

_PBKDF2_ITERATIONS = 260_000
_MIN_PASSWORD_LENGTH = 6
_SECRET_FILE = DATA_DIR / "secret_key.txt"
_cached_secret: str | None = None


def hash_password(password: str) -> str:
    salt = secrets.token_hex(16)
    digest = hashlib.pbkdf2_hmac(
        "sha256", password.encode("utf-8"), salt.encode("ascii"), _PBKDF2_ITERATIONS
    )
    return f"pbkdf2_sha256${_PBKDF2_ITERATIONS}${salt}${digest.hex()}"


def verify_password(password: str, stored: str) -> bool:
    try:
        algorithm, iterations, salt, expected = stored.split("$", 3)
        if algorithm != "pbkdf2_sha256":
            return False
        digest = hashlib.pbkdf2_hmac(
            "sha256", password.encode("utf-8"), salt.encode("ascii"), int(iterations)
        )
        return hmac.compare_digest(digest.hex(), expected)
    except (ValueError, AttributeError):
        return False


def password_ok(password: str) -> bool:
    return len(password) >= _MIN_PASSWORD_LENGTH


def get_secret_key() -> str:
    global _cached_secret
    if _cached_secret:
        return _cached_secret
    configured = (settings.secret_key or "").strip()
    if configured:
        _cached_secret = configured
        return _cached_secret
    if _SECRET_FILE.is_file():
        _cached_secret = _SECRET_FILE.read_text(encoding="utf-8").strip()
    if not _cached_secret:
        _cached_secret = secrets.token_hex(32)
        _SECRET_FILE.parent.mkdir(parents=True, exist_ok=True)
        _SECRET_FILE.write_text(_cached_secret, encoding="utf-8")
    return _cached_secret


def create_access_token(user_id: str, nickname: str) -> str:
    now = datetime.now(timezone.utc)
    payload = {
        "sub": user_id,
        "nickname": nickname,
        "iat": now,
        "exp": now + timedelta(days=max(1, int(settings.jwt_expire_days))),
    }
    return jwt.encode(payload, get_secret_key(), algorithm="HS256")


def decode_access_token(token: str) -> dict:
    """Decode a token; raises ``ValueError`` when the token is unusable."""
    try:
        return jwt.decode(token, get_secret_key(), algorithms=["HS256"])
    except jwt.InvalidTokenError as exc:  # pragma: no cover - message passthrough
        raise ValueError(str(exc)) from exc
