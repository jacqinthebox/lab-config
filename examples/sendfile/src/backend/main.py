"""sendfile backend: a FastAPI JSON API over Dapr, plus the static UI.

The backend imports no cloud SDK and holds no connection strings.
See dapr.py for the sidecar client.

Endpoints:
- GET    /healthz            liveness, no sidecar dependency
- GET    /api/limit          the upload limit from Key Vault
- GET    /api/files          file metadata from PostgreSQL
- POST   /api/files?name=    store a blob and its metadata
- DELETE /api/files/{name}   remove the blob and its metadata
- /                          the static UI

Run locally: python main.py. In the container: uvicorn main:app.
"""

import hashlib
import re
import time
from datetime import datetime, timezone
from pathlib import Path

from fastapi import FastAPI, HTTPException, Query, Request, Response
from fastapi.staticfiles import StaticFiles

import dapr
from dapr import DaprError

UI_DIR = Path(__file__).resolve().parent.parent / "ui"
NAME_PATTERN = re.compile(r"^[A-Za-z0-9._-]{1,100}$")
SECRET_LIMIT = "max-upload-bytes"
SECRET_CACHE_SECONDS = 60
PAGE_LIMIT = 50

app = FastAPI(title="sendfile", docs_url=None, redoc_url=None)

_limit_cache = (0.0, None)


def upload_limit() -> int:
    """The upload limit from Key Vault, cached for a minute."""
    global _limit_cache
    now = time.monotonic()
    if _limit_cache[1] is None or now - _limit_cache[0] > SECRET_CACHE_SECONDS:
        _limit_cache = (now, int(dapr.get_secret(dapr.SECRETS, SECRET_LIMIT)))
    return _limit_cache[1]


def sidecar_error(error: DaprError, status: int) -> HTTPException:
    # 503 for reads the app can retry, 502 for writes that failed midway.
    return HTTPException(status_code=status, detail=str(error))


@app.get("/healthz")
def healthz() -> str:
    return "ok"


@app.get("/api/limit")
def limit() -> dict:
    try:
        return {"limitBytes": upload_limit()}
    except DaprError as error:
        raise sidecar_error(error, 503) from error


@app.get("/api/files")
def files() -> dict:
    try:
        return {"files": dapr.list_meta(PAGE_LIMIT)}
    except DaprError as error:
        raise sidecar_error(error, 503) from error


@app.post("/api/files", status_code=201)
async def upload(request: Request, name: str = Query(min_length=1)) -> dict:
    if not NAME_PATTERN.match(name):
        raise HTTPException(status_code=400, detail="invalid file name")
    size = int(request.headers.get("Content-Length", 0))
    try:
        cap = upload_limit()
    except DaprError as error:
        raise sidecar_error(error, 503) from error
    if size > cap:
        raise HTTPException(status_code=413, detail="limit is %d bytes" % cap)

    content = await request.body()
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
        raise sidecar_error(error, 502) from error
    return meta


@app.delete("/api/files/{name}", status_code=204)
def remove(name: str) -> Response:
    if not NAME_PATTERN.match(name):
        raise HTTPException(status_code=400, detail="invalid file name")
    try:
        dapr.delete_blob(name)
        dapr.delete_meta(name)
    except DaprError as error:
        raise sidecar_error(error, 502) from error
    return Response(status_code=204)


app.mount("/", StaticFiles(directory=UI_DIR, html=True), name="ui")


if __name__ == "__main__":
    import uvicorn

    uvicorn.run(app, host="0.0.0.0", port=8080, log_level="info")
