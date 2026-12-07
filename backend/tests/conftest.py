from __future__ import annotations

import os
import shutil
import tempfile
import time
from pathlib import Path

import pytest
from fastapi.testclient import TestClient


TEST_DATA_DIR = Path(tempfile.mkdtemp(prefix="dcp-pytest-"))
os.environ["DCP_DATA_DIR"] = str(TEST_DATA_DIR)
os.environ["DATABASE_URL"] = f"sqlite:///{(TEST_DATA_DIR / 'test.db').as_posix()}"
os.environ["AI_MODE"] = "mock"
os.environ["TRIPORSR_ENDPOINT"] = ""
os.environ["WEB_SEARCH_ENABLED"] = "false"
os.environ["IMAGE_SEARCH_ENABLED"] = "false"
for key in ("DEEPSEEK_API_KEY", "ARK_API_KEY"):
    os.environ[key] = ""

from app.database import engine  # noqa: E402
from app.main import app  # noqa: E402


@pytest.fixture(scope="session")
def client():
    with TestClient(app) as test_client:
        yield test_client
    engine.dispose()
    shutil.rmtree(TEST_DATA_DIR, ignore_errors=True)


@pytest.fixture(scope="session")
def data_dir() -> Path:
    return TEST_DATA_DIR


def wait_for_task(client: TestClient, task_id: str, timeout: float = 25.0) -> dict:
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        task = client.get(f"/api/tasks/{task_id}").json()
        if task["status"] in {"succeeded", "failed", "needs_user_action", "skipped"}:
            return task
        time.sleep(0.2)
    raise AssertionError(f"task {task_id} did not finish in {timeout}s")
