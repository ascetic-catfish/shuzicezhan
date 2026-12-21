"""One-command regression for the per-venue Web builds.

Serves `godot/build/web` with the COOP/COEP headers the threaded Godot build
needs, opens each venue build in a real browser through Playwright, captures a
screenshot, and prints a pass/fail table.

Usage:
    python scripts/verify_web_builds.py [--venues gallery,tech] [--port 8130]
                                        [--wait 15000] [--out .captures]

Requires: Node + playwright-core (frontend/node_modules) and Microsoft Edge.
"""

from __future__ import annotations

import argparse
import functools
import http.server
import json
import re
import subprocess
import sys
import threading
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WEB_ROOT = ROOT / "godot" / "build" / "web"
SHOT_SCRIPT = ROOT / "frontend" / "_webtest_enter.mjs"
VENUES = ["gallery", "modern", "tech", "chinese", "campus", "museum"]
CLICK = "640,455"


class Handler(http.server.SimpleHTTPRequestHandler):
    def translate_path(self, path: str) -> str:
        if path.startswith("/bundles/"):
            from urllib.parse import unquote

            rest = unquote(path[len("/bundles/"):].split("?", 1)[0].split("#", 1)[0])
            candidate = (ROOT / "data" / "exports" / rest).resolve()
            if str(candidate).startswith(str((ROOT / "data" / "exports").resolve())):
                return str(candidate)
        return super().translate_path(path)

    def end_headers(self) -> None:
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cross-Origin-Resource-Policy", "cross-origin")
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def guess_type(self, path: str) -> str:
        if path.endswith(".wasm"):
            return "application/wasm"
        if path.endswith(".pck"):
            return "application/octet-stream"
        return super().guess_type(path)

    def log_message(self, fmt: str, *args) -> None:  # keep the table readable
        pass


def serve(port: int) -> http.server.ThreadingHTTPServer:
    handler = functools.partial(Handler, directory=str(WEB_ROOT))
    server = http.server.ThreadingHTTPServer(("127.0.0.1", port), handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server


def run_venue(venue: str, port: int, wait_ms: int, out_dir: Path) -> dict:
    url = f"http://127.0.0.1:{port}/{venue}/index.html?venue={venue}"
    shot = out_dir / f"pack_{venue}.png"
    result = subprocess.run(
        ["node", str(SHOT_SCRIPT), url, str(shot), CLICK, str(wait_ms)],
        cwd=str(ROOT / "frontend"),
        capture_output=True,
        text=True,
        errors="replace",
        timeout=600,
    )
    log = result.stdout + result.stderr
    built = next((line for line in log.splitlines() if "built meshes=" in line), "")
    quality = next((line for line in log.splitlines() if "quality=" in line), "")
    # The greybox placeholders must survive the venue build: if static batching
    # absorbs them, hide_all_placeholders() can no longer remove the plinths and
    # empty frames, and every anchor shows a phantom stand next to the exhibit.
    greybox = re.search(r"placeholder_meshes=(\d+)", log)
    greybox_meshes = int(greybox.group(1)) if greybox else -1
    return {
        "venue": venue,
        "built": "built meshes=" in log,
        "quality": "quality=medium" in log or "quality=high" in log,
        "greybox_meshes": greybox_meshes,
        "greybox": greybox_meshes > 0,
        "screenshot": shot.is_file(),
        "build_line": built.replace("[log] ", "").strip(),
        "quality_line": quality.replace("[log] ", "").strip(),
        "exit": result.returncode,
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--venues", default=",".join(VENUES))
    parser.add_argument("--port", type=int, default=8130)
    parser.add_argument("--wait", type=int, default=15000)
    parser.add_argument("--out", default=".captures")
    args = parser.parse_args()

    if not (WEB_ROOT / "index.html").is_file():
        raise SystemExit(f"no Web build at {WEB_ROOT}")
    venues = [item.strip() for item in args.venues.split(",") if item.strip()]
    out_dir = (ROOT / args.out).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    server = serve(args.port)
    print(f"serving {WEB_ROOT} on http://127.0.0.1:{args.port}")
    rows = []
    try:
        for venue in venues:
            row = run_venue(venue, args.port, args.wait, out_dir)
            rows.append(row)
            ok = row["built"] and row["screenshot"] and row["greybox"]
            status = "PASS" if ok else "FAIL"
            print(f"{status:4s} {venue:8s} greybox={row['greybox_meshes']:>4d}  {row['build_line'][:60]}")
    finally:
        server.shutdown()

    summary = {
        "venues": rows,
        "passed": sum(
            1
            for row in rows
            if row["built"] and row["screenshot"] and row["greybox"]
        ),
        "total": len(rows),
    }
    (out_dir / "web_pack_report.json").write_text(
        json.dumps(summary, indent=1, ensure_ascii=False), encoding="utf-8"
    )
    print(f"passed {summary['passed']}/{summary['total']}")
    if summary["passed"] != summary["total"]:
        sys.exit(1)


if __name__ == "__main__":
    main()