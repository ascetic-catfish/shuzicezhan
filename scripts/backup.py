from __future__ import annotations

import json
import os
import sqlite3
import tempfile
import zipfile
from datetime import datetime
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
DATA_DIR = Path(os.getenv("DCP_DATA_DIR", str(ROOT / "data"))).resolve()
BACKUP_DIR = DATA_DIR / "backups"


def main() -> int:
    database = DATA_DIR / "curation.db"
    if not database.is_file():
        raise SystemExit(f"数据库不存在：{database}")
    BACKUP_DIR.mkdir(parents=True, exist_ok=True)
    timestamp = datetime.now().strftime("%Y%m%d-%H%M%S")
    target = BACKUP_DIR / f"dcp-backup-{timestamp}.zip"

    with tempfile.TemporaryDirectory(prefix="dcp-backup-") as temp_dir:
        snapshot = Path(temp_dir) / "curation.db"
        source = sqlite3.connect(f"file:{database.as_posix()}?mode=ro", uri=True)
        destination = sqlite3.connect(snapshot)
        try:
            source.backup(destination)
        finally:
            destination.close()
            source.close()

        uploads = DATA_DIR / "uploads"
        generated = DATA_DIR / "generated"
        files = []
        for folder, prefix in ((uploads, "uploads"), (generated, "generated")):
            if folder.is_dir():
                for item in folder.rglob("*"):
                    if item.is_file():
                        files.append((item, f"{prefix}/{item.relative_to(folder).as_posix()}"))

        manifest = {
            "format": "digital-curation-platform/backup-v1",
            "created_at": datetime.now().astimezone().isoformat(),
            "database": "database/curation.db",
            "uploaded_file_count": sum(1 for _, name in files if name.startswith("uploads/")),
            "generated_file_count": sum(1 for _, name in files if name.startswith("generated/")),
            "note": "数据库通过 SQLite backup API 生成一致性快照，可包含 WAL 中已提交数据。",
        }
        with zipfile.ZipFile(target, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            archive.write(snapshot, "database/curation.db")
            for item, name in files:
                archive.write(item, name)
            archive.writestr("manifest.json", json.dumps(manifest, ensure_ascii=False, indent=2))

    print(target)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

