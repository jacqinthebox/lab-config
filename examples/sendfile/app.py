"""sendfile: upload a file, it lands in object storage.

The app only talks to its Dapr sidecar (binding "files"). Which storage backs
that binding (Azure Blob, S3, ...) is the Dapr component's business, not the
app's. Standard library only, so the stock python image runs it as is.
"""

import base64
import json
import os
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

DAPR = f"http://localhost:{os.environ.get('DAPR_HTTP_PORT', '3500')}/v1.0/bindings/files"

PAGE = """<!doctype html>
<html><head><meta charset="utf-8"><title>sendfile</title>
<style>body{font-family:system-ui;max-width:40rem;margin:3rem auto;padding:0 1rem}
li{margin:.3rem 0}code{background:#eee;padding:0 .3rem}</style></head>
<body><h1>sendfile</h1>
<p>Files go to object storage through Dapr. This app does not know which cloud.</p>
<input type="file" id="f"> <button onclick="send()">Send</button>
<p id="s"></p><h2>Stored files</h2><ul>%s</ul>
<script>
async function send(){const f=document.getElementById('f').files[0];if(!f)return;
document.getElementById('s').textContent='Sending...';
const r=await fetch('/upload?name='+encodeURIComponent(f.name),{method:'POST',body:f});
document.getElementById('s').textContent=r.ok?'Stored.':'Failed: '+await r.text();
if(r.ok)setTimeout(()=>location.reload(),500);}
</script></body></html>"""


def dapr(operation, data="", metadata=None):
    body = json.dumps({"operation": operation, "data": data, "metadata": metadata or {}}).encode()
    request = urllib.request.Request(DAPR, data=body, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=30) as response:
        return response.read()


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/":
            self.send_error(404)
            return
        try:
            names = [item.get("Name") or item.get("name") for item in json.loads(dapr("list", {}) or b"[]")]
        except Exception as error:  # show the error on the page instead of a blank 500
            names = [f"(listing failed: {error})"]
        items = "".join(f"<li><code>{n}</code></li>" for n in names) or "<li>none yet</li>"
        self._reply(200, "text/html", (PAGE % items).encode())

    def do_POST(self):
        query = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
        name = os.path.basename(query.get("name", [""])[0])
        if not self.path.startswith("/upload") or not name:
            self.send_error(400)
            return
        content = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        try:
            dapr("create", base64.b64encode(content).decode(), {"blobName": name})
        except Exception as error:
            self._reply(502, "text/plain", str(error).encode())
            return
        self._reply(200, "text/plain", b"ok")

    def _reply(self, status, content_type, body):
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    ThreadingHTTPServer(("", 8080), Handler).serve_forever()
