"""sendfile backend: a small FastAPI app that only talks to Dapr.

Which storage, database and vault sit behind the sidecar is the job of
the Dapr components the platform provisions. The app never knows.

Endpoints:
- GET    /healthz            liveness
- GET    /api/limit          the upload limit from Key Vault
- GET    /api/files          file metadata from PostgreSQL
- POST   /api/files?name=    store a blob and its metadata
- DELETE /api/files/{name}   remove the blob and its metadata
- /                          the static UI

Run locally: python main.py. In the container: uvicorn main:app.
"""

import base64
import hashlib
import json
import os
import re
import time
from datetime import datetime, timezone
from pathlib import Path

import httpx
from fastapi import FastAPI, HTTPException, Query, Request, Response
from fastapi.staticfiles import StaticFiles

DAPR = "http://localhost:" + os.environ.get("DAPR_HTTP_PORT", "3500")
FILES_BINDING = os.environ.get("CONNECTION_FILES_COMPONENTNAME", "files")
STATE_STORE = os.environ.get("CONNECTION_STATE_COMPONENTNAME", "statestore")
SECRET_STORE = os.environ.get("CONNECTION_SECRETS_COMPONENTNAME", "secretstore")

NAME_PATTERN = re.compile(r"^[A-Za-z0-9._-]{1,100}$")
SECRET_LIMIT = "max-upload-bytes"

app = FastAPI()
ui = Path(__file__).resolve().parent.parent / "ui"


async def dapr(method: str, path: str, body=None) -> bytes:
    """One call to the Dapr sidecar. Raises 503 when it fails."""
    try:
        async with httpx.AsyncClient(base_url=DAPR, timeout=30) as client:
            response = await client.request(method, path, json=body)
    except httpx.HTTPError as error:
        raise HTTPException(status_code=503, detail=f"Dapr: {error}")
    if response.status_code >= 400:
        raise HTTPException(status_code=503, detail=response.text)
    return response.content


async def get_secret(name: str) -> str:
    payload = json.loads(await dapr("GET", f"/v1.0/secrets/{SECRET_STORE}/{name}"))
    if not payload:
        raise HTTPException(status_code=503, detail=f"secret {name} not found")
    return next(iter(payload.values()))


limit_cache = (0.0, None)


async def get_limit() -> int:
    """The upload limit from Key Vault, cached for a minute."""
    global limit_cache
    read_at, limit = limit_cache
    if limit is None or time.monotonic() - read_at > 60:
        limit = int(await get_secret(SECRET_LIMIT))
        limit_cache = (time.monotonic(), limit)
    return limit


@app.get("/healthz")
async def healthz():
    return "ok"


@app.get("/api/limit")
async def read_limit():
    return {"limitBytes": await get_limit()}


@app.get("/api/files")
async def list_files():
    query = {
        "filter": {},
        "sort": [{"key": "uploadedAt", "order": "DESC"}],
        "page": {"limit": 50},
    }
    result = json.loads(
        await dapr("POST", f"/v1.0-alpha1/state/{STATE_STORE}/query", query)
    )
    return {"files": [item.get("data") or {} for item in result.get("results", [])]}


@app.post("/api/files", status_code=201)
async def upload(request: Request, name: str = Query(min_length=1)):
    if not NAME_PATTERN.match(name):
        raise HTTPException(status_code=400, detail="invalid file name")

    content = await request.body()
    limit = await get_limit()
    if len(content) > limit:
        raise HTTPException(status_code=413, detail=f"limit is {limit} bytes")

    await dapr("POST", f"/v1.0/bindings/{FILES_BINDING}", {
        "operation": "create",
        "data": base64.b64encode(content).decode(),
        "metadata": {"blobName": name},
    })
    meta = {
        "name": name,
        "size": len(content),
        "sha256": hashlib.sha256(content).hexdigest(),
        "uploadedAt": datetime.now(timezone.utc).isoformat(timespec="seconds"),
    }
    await dapr("POST", f"/v1.0/state/{STATE_STORE}?metadata.contentType=application/json",
               [{"key": name, "value": meta}])
    return meta


@app.delete("/api/files/{name}", status_code=204)
async def remove(name: str):
    if not NAME_PATTERN.match(name):
        raise HTTPException(status_code=400, detail="invalid file name")

    await dapr("POST", f"/v1.0/bindings/{FILES_BINDING}", {
        "operation": "delete",
        "data": "",
        "metadata": {"blobName": name},
    })
    await dapr("DELETE", f"/v1.0/state/{STATE_STORE}/{name}")
    return Response(status_code=204)


app.mount("/", StaticFiles(directory=ui, html=True), name="ui")


if __name__ == "__main__":
    import uvicorn

    uvicorn.run(app, host="0.0.0.0", port=8080)
