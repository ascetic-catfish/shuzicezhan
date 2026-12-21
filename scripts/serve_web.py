"""Static server for the Godot Web exhibition builds.

The tour page (Next.js) hands the visitor over to a Godot Web build as its own
top-level page, and that build needs three things this server provides:

- COOP/COEP on every response, because the threaded Web export uses
  SharedArrayBuffer (an isolated document is the browser's requirement);
- /bundles/<id>/... mapped to data/exports, so a venue build can load an
  exhibition bundle over HTTP instead of the local filesystem;
- /api/... proxied to the FastAPI backend on 127.0.0.1:8000, which keeps the
  AI narrator same-origin (no CORS, no absolute host baked into the build).

It also sends Cache-Control: no-cache with Last-Modified, so revisiting a venue
revalidates into a 304 instead of re-downloading the 114-148 MB index.pck.

Usage:
    python scripts/serve_web.py [--port 8130] [--api-port 8000] [--venue museum]
"""

from __future__ import annotations

import argparse
import functools
import http.client
import http.server
import os
import sys
from pathlib import Path
from urllib.parse import unquote

ROOT_DIR = Path(__file__).resolve().parent.parent
WEB_ROOT = ROOT_DIR / "godot" / "build" / "web"
BUNDLES = ROOT_DIR / "data" / "exports"
DEFAULT_PORT = int(os.environ.get("WEBTEST_PORT", "8130"))
DEFAULT_API_PORT = int(os.environ.get("WEBTEST_API_PORT", "8000"))


class Handler(http.server.SimpleHTTPRequestHandler):
    api_port = DEFAULT_API_PORT

    def translate_path(self, path: str) -> str:
        if path.startswith("/bundles/"):
            rest = unquote(path[len("/bundles/"):].split("?", 1)[0].split("#", 1)[0])
            candidate = (BUNDLES / rest).resolve()
            if str(candidate).startswith(str(BUNDLES.resolve())):
                return str(candidate)
        return super().translate_path(path)

    def do_GET(self) -> None:
        if self.path.startswith("/api/"):
            return self._proxy("GET")
        return super().do_GET()

    def do_HEAD(self) -> None:
        if self.path.startswith("/api/"):
            return self._proxy("HEAD")
        return super().do_HEAD()

    def do_POST(self) -> None:
        if self.path.startswith("/api/"):
            return self._proxy("POST")
        self.send_error(405)

    def do_OPTIONS(self) -> None:
        if self.path.startswith("/api/"):
            return self._proxy("OPTIONS")
        self.send_error(405)

    def _proxy(self, method: str) -> None:
        length = int(self.headers.get("content-length") or 0)
        body = self.rfile.read(length) if length else None
        headers = {
            key: value
            for key, value in self.headers.items()
            if key.lower() not in ("host", "connection")
        }
        try:
            conn = http.client.HTTPConnection("127.0.0.1", self.api_port, timeout=180)
            conn.request(method, self.path, body=body, headers=headers)
            response = conn.getresponse()
            data = response.read()
        except OSError as exc:
            payload = ('{"detail":"backend unreachable: %s"}' % exc).encode("utf-8")
            self.send_response(502)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)
            return
        self.send_response(response.status)
        for key, value in response.getheaders():
            if key.lower() in ("transfer-encoding", "connection", "content-length"):
                continue
            self.send_header(key, value)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        if method != "HEAD":
            self.wfile.write(data)
        conn.close()

    def end_headers(self) -> None:
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cross-Origin-Resource-Policy", "cross-origin")
        # SimpleHTTPRequestHandler already sends Last-Modified, so no-cache turns
        # a repeat visit into a conditional GET answered with 304.
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()

    def guess_type(self, path: str) -> str:
        if path.endswith(".wasm"):
            return "application/wasm"
        if path.endswith(".pck"):
            return "application/octet-stream"
        return super().guess_type(path)

    def log_message(self, fmt: str, *args) -> None:
        print("%s - %s" % (self.address_string(), fmt % args), flush=True)


def build_venues() -> list[str]:
    if not WEB_ROOT.is_dir():
        return []
    return sorted(
        p.name
        for p in WEB_ROOT.iterdir()
        if p.is_dir() and (p / "index.html").is_file()
    )


def main() -> int:
    parser = argparse.ArgumentParser(description="Serve the Godot Web exhibition builds.")
    parser.add_argument("--port", type=int, default=DEFAULT_PORT)
    parser.add_argument("--api-port", type=int, default=DEFAULT_API_PORT)
    parser.add_argument("--venue", default="museum")
    args = parser.parse_args()

    venues = build_venues()
    if not venues:
        print(
            "no web build found at %s\n"
            "build one first:  powershell -ExecutionPolicy Bypass -File scripts\\build_web_packs.ps1 -Full\n"
            "or:               python scripts/build_web_packs.py --full" % WEB_ROOT,
            file=sys.stderr,
        )
        return 2
    venue = args.venue if args.venue in venues else venues[0]

    Handler.api_port = args.api_port
    handler = functools.partial(Handler, directory=str(WEB_ROOT))
    server = http.server.ThreadingHTTPServer(("127.0.0.1", args.port), handler)
    print(
        "serving %s on http://127.0.0.1:%d (api -> 127.0.0.1:%d, venues: %s)"
        % (WEB_ROOT, args.port, args.api_port, ", ".join(venues)),
        flush=True,
    )
    print("open http://127.0.0.1:%d/%s/index.html?venue=%s" % (args.port, venue, venue), flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())