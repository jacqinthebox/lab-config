"""sendfile backend: a JSON API over Dapr, plus the static UI.

The backend imports no cloud SDK and holds no connection strings.
See dapr.py for the sidecar client.

Endpoints:
- GET    /healthz            liveness, no sidecar dependency
- GET    /api/limit          the upload limit from Key Vault
- GET    /api/files          file metadata from PostgreSQL
- POST   /api/files?name=    store a blob and its metadata
- DELETE /api/files/{name}   remove the blob and its metadata
- GET    /, /app.js, /style.css   the static UI
"""

import hashlib
import json
import os
import re
import time
import urllib.parse
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import dapr
from dapr import DaprError

UI_DIR = Path(__file__).resolve().parent.parent / "ui"
NAME_PATTERN = re.compile(r"^[A-Za-z0-9._-]{1,100}$")
SECRET_LIMIT = "max-upload-bytes"
SECRET_CACHE_SECONDS = 60
PAGE_LIMIT = 50

_limit_cache = (0.0, None)


def upload_limit():
    """The upload limit from Key Vault, cached for a minute."""
    global _limit_cache
    now = time.monotonic()
    if _limit_cache[1] is None or now - _limit_cache[0] > SECRET_CACHE_SECONDS:
        _limit_cache = (now, int(dapr.get_secret(dapr.SECRETS, SECRET_LIMIT)))
    return _limit_cache[1]


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        path = urllib.parse.urlparse(self.path).path
        if path == "/healthz":
            return self._reply(200, "text/plain", b"ok")
        if path == "/api/limit":
            try:
                return self._json(200, {"limitBytes": upload_limit()})
            except DaprError as error:
                return self._json(503, {"error": str(error)})
        if path == "/api/files":
            try:
                return self._json(200, {"files": dapr.list_meta(PAGE_LIMIT)})
            except DaprError as error:
                return self._json(503, {"error": str(error)})
        return self._static(path)

    def do_POST(self):
        query = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
        name = os.path.basename(query.get("name", [""])[0])
        if urllib.parse.urlparse(self.path).path != "/api/files" or not name:
            return self._json(400, {"error": "bad request"})
        if not NAME_PATTERN.match(name):
            return self._json(400, {"error": "invalid file name"})

        size = int(self.headers.get("Content-Length", 0))
        try:
            limit = upload_limit()
        except DaprError as error:
            return self._json(503, {"error": str(error)})
        if size > limit:
            return self._json(413, {"error": "limit is %d bytes" % limit})

        content = self.rfile.read(size)
        meta = {
            "name": name,
            "size": len(content),
            "sha256": hashlib.sha256(content).hexdigest(),
            "uploadedAt": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        }
        try:
            dapr.put_blob(name, content)
            dapr.save_meta(name, meta)
        except DaprError as error:
            return self._json(502, {"error": str(error)})
        return self._json(201, meta)

    def do_DELETE(self):
        name = urllib.parse.unquote(
            urllib.parse.urlparse(self.path).path.removeprefix("/api/files/")
        )
        if not NAME_PATTERN.match(name):
            return self._json(400, {"error": "invalid file name"})
        try:
            dapr.delete_blob(name)
            dapr.delete_meta(name)
        except DaprError as error:
            return self._json(502, {"error": str(error)})
        return self._json(204, None)

    def _static(self, path):
        files = {"": ("index.html", "text/html"),
                 "/": ("index.html", "text/html"),
                 "/app.js": ("app.js", "text/javascript"),
                 "/style.css": ("style.css", "text/css")}
        if path not in files:
            return self._reply(404, "text/plain", b"not found")
        filename, content_type = files[path]
        try:
            body = (UI_DIR / filename).read_bytes()
        except OSError:
            return self._reply(500, "text/plain", b"UI file missing")
        self._reply(200, content_type, body)

    def _json(self, status, payload):
        body = b"" if payload is None else json.dumps(payload).encode()
        self._reply(status, "application/json", body)

    def _reply(self, status, content_type, body):
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, format, *args):  # noqa: A002 - base class name
        print("%s - %s" % (self.address_string(), format % args), flush=True)


if __name__ == "__main__":
    print("sendfile backend on :8080, ui from %s" % UI_DIR, flush=True)
    ThreadingHTTPServer(("", 8080), Handler).serve_forever()
