"""sendfile: file upload demo that speaks only to Dapr.

The app is cloud agnostic on purpose. It never imports a cloud SDK.
Which storage, database and vault sit behind the sidecar is the job of
the Dapr components the platform provisions.

- Upload and delete go through the output binding `files`.
- File metadata goes to the state store `statestore` (PostgreSQL).
- The upload limit comes from the secret store `secretstore` (Key Vault).
"""

import base64
import hashlib
import json
import os
import time
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


def _setting(name, default):
    # A Radius connection injects CONNECTION_<NAME>_<PROPERTY> variables,
    # and the component name is one of them. A rename on the platform side
    # then needs no change here.
    return os.environ.get(name) or default


DAPR = "http://localhost:%s" % _setting("DAPR_HTTP_PORT", "3500")
BINDING = _setting("CONNECTION_FILES_COMPONENTNAME", "files")
STATE = _setting("CONNECTION_STATE_COMPONENTNAME", "statestore")
SECRETS = _setting("CONNECTION_SECRETS_COMPONENTNAME", "secretstore")

SECRET_LIMIT = "max-upload-bytes"
SECRET_CACHE_SECONDS = 60
PAGE_LIMIT = 50

PAGE = """<!doctype html>
<html><head><meta charset="utf-8"><title>sendfile</title>
<style>
body{font-family:system-ui;max-width:44rem;margin:3rem auto;padding:0 1rem}
table{border-collapse:collapse;width:100%%}
td,th{border:1px solid #ccc;padding:.3rem .5rem;text-align:left;font-size:.9rem}
code{background:#eee;padding:0 .3rem}button{cursor:pointer}
.small{color:#666;font-size:.85rem}
</style></head>
<body><h1>sendfile</h1>
<p>Files go to object storage, metadata to PostgreSQL, and the upload
limit comes from Key Vault. All three through Dapr, so this app does
not know which cloud it runs on.</p>
<input type="file" id="f"> <button onclick="send()">Send</button>
<p id="s"></p>
<h2>Stored files</h2>
<table><tr><th>Name</th><th>Size</th><th>Uploaded</th><th></th></tr>%s</table>
<p class="small">Limit: %s. %s</p>
<script>
async function send(){
  const f=document.getElementById('f').files[0];if(!f)return;
  document.getElementById('s').textContent='Sending...';
  const r=await fetch('/upload?name='+encodeURIComponent(f.name),{method:'POST',body:f});
  document.getElementById('s').textContent=r.ok?'Stored.':'Failed: '+await r.text();
  if(r.ok)setTimeout(()=>location.reload(),500);}
async function drop(n){
  const r=await fetch('/delete?name='+encodeURIComponent(n),{method:'POST'});
  if(r.ok)setTimeout(()=>location.reload(),300);else alert(await r.text());}
</script></body></html>"""


def call(method, path, body=None):
    data = None if body is None else json.dumps(body).encode()
    request = urllib.request.Request(
        DAPR + path, data=data, headers={"Content-Type": "application/json"}
    )
    request.get_method = lambda: method
    with urllib.request.urlopen(request, timeout=30) as response:
        return response.read()


def get_secret(name):
    # A name/value store returns {name: value}; a multi-key store returns
    # the keys directly. Take the first value either way.
    payload = json.loads(call("GET", "/v1.0/secrets/%s/%s" % (SECRETS, name)))
    return next(iter(payload.values()))


_limit_cache = (0.0, None)


def upload_limit():
    # Cached, so a rotated secret is picked up within a minute.
    global _limit_cache
    now = time.monotonic()
    if _limit_cache[1] is None or now - _limit_cache[0] > SECRET_CACHE_SECONDS:
        _limit_cache = (now, int(get_secret(SECRET_LIMIT)))
    return _limit_cache[1]


def list_files():
    # The state query API is alpha: the endpoint is v1.0-alpha1.
    body = {
        "filter": {},
        "sort": [{"key": "uploadedAt", "order": "DESC"}],
        "page": {"limit": PAGE_LIMIT},
    }
    result = json.loads(call("POST", "/v1.0-alpha1/state/%s/query" % STATE, body))
    return [item.get("data") or {} for item in result.get("results", [])]


def save_meta(name, size, digest):
    call(
        "POST",
        "/v1.0/state/%s?metadata.contentType=application/json" % STATE,
        [{
            "key": name,
            "value": {
                "name": name,
                "size": size,
                "sha256": digest,
                "uploadedAt": datetime.now(timezone.utc)
                .isoformat(timespec="seconds"),
            },
        }],
    )


def drop_meta(name):
    call("DELETE", "/v1.0/state/%s/%s" % (STATE, name))


def human(size):
    if size < 1024:
        return "%d B" % size
    for unit in ("KB", "MB", "GB"):
        size /= 1024.0
        if size < 1024 or unit == "GB":
            return "%.1f %s" % (size, unit)


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/healthz":
            self._reply(200, "text/plain", b"ok")
            return
        if self.path != "/":
            self._reply(404, "text/plain", b"not found")
            return
        problem = ""
        try:
            limit = upload_limit()
        except Exception as error:
            limit = None
            problem = "Key Vault not reachable: %s" % error
        rows, list_problem = "", ""
        try:
            for meta in list_files():
                name = str(meta.get("name", "?"))
                rows += (
                    "<tr><td><code>%s</code></td><td>%s</td><td>%s</td>"
                    "<td><button onclick=\"drop('%s')\">delete</button></td>"
                    "</tr>"
                    % (name, human(int(meta.get("size", 0))),
                       meta.get("uploadedAt", "?"), name)
                )
            rows = rows or '<tr><td colspan="4">none yet</td></tr>'
        except Exception as error:
            list_problem = "PostgreSQL not reachable: %s" % error
        shown = ("%d bytes" % limit) if limit else "unknown"
        note = " ".join(x for x in (problem, list_problem) if x)
        self._reply(200, "text/html", (PAGE % (rows, shown, note)).encode())

    def do_POST(self):
        query = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
        name = os.path.basename(query.get("name", [""])[0])
        if self.path.startswith("/upload") and name:
            self._upload(name)
        elif self.path.startswith("/delete") and name:
            self._delete(name)
        else:
            self._reply(400, "text/plain", b"bad request")

    def _upload(self, name):
        content = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        try:
            limit = upload_limit()
            if len(content) > limit:
                self._reply(413, "text/plain",
                            ("limit is %d bytes" % limit).encode())
                return
            call("POST", "/v1.0/bindings/%s" % BINDING, {
                "operation": "create",
                "data": base64.b64encode(content).decode(),
                "metadata": {"blobName": name},
            })
            save_meta(name, len(content), hashlib.sha256(content).hexdigest())
        except Exception as error:
            self._reply(502, "text/plain", str(error).encode())
            return
        self._reply(200, "text/plain", b"ok")

    def _delete(self, name):
        try:
            call("POST", "/v1.0/bindings/%s" % BINDING, {
                "operation": "delete",
                "data": "",
                "metadata": {"blobName": name},
            })
            drop_meta(name)
        except Exception as error:
            self._reply(502, "text/plain", str(error).encode())
            return
        self._reply(200, "text/plain", b"ok")

    def _reply(self, status, content_type, body):
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, format, *args):  # noqa: A002 - base class name
        print("%s - %s" % (self.address_string(), format % args), flush=True)


if __name__ == "__main__":
    ThreadingHTTPServer(("", 8080), Handler).serve_forever()
