"""Minimal Dapr HTTP sidecar client for sendfile.

The app speaks only to the sidecar. Which storage, database and vault
sit behind it is the job of the components the platform provisions.
"""

import base64
import json
import os
import urllib.request


def _setting(name, default):
    # A Radius connection injects CONNECTION_<NAME>_<PROPERTY> variables,
    # and the component name is one of them. A rename on the platform side
    # then needs no change here.
    return os.environ.get(name) or default


BASE = "http://localhost:%s" % _setting("DAPR_HTTP_PORT", "3500")
BINDING = _setting("CONNECTION_FILES_COMPONENTNAME", "files")
STATE = _setting("CONNECTION_STATE_COMPONENTNAME", "statestore")
SECRETS = _setting("CONNECTION_SECRETS_COMPONENTNAME", "secretstore")


class DaprError(Exception):
    pass


def call(method, path, body=None):
    """Call the sidecar and return the raw response body."""
    data = None if body is None else json.dumps(body).encode()
    request = urllib.request.Request(
        BASE + path, data=data, headers={"Content-Type": "application/json"}
    )
    request.get_method = lambda: method
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            return response.read()
    except urllib.error.URLError as error:
        raise DaprError("sidecar not reachable: %s" % error.reason) from error
    except Exception as error:
        raise DaprError(str(error)) from error


def get_secret(store, name):
    """Read one secret. A name/value store returns {name: value}; a
    multi-key store returns the keys directly. Take the first value."""
    payload = json.loads(call("GET", "/v1.0/secrets/%s/%s" % (store, name)))
    return next(iter(payload.values()))


def put_blob(name, content):
    call("POST", "/v1.0/bindings/%s" % BINDING, {
        "operation": "create",
        "data": base64.b64encode(content).decode(),
        "metadata": {"blobName": name},
    })


def delete_blob(name):
    call("POST", "/v1.0/bindings/%s" % BINDING, {
        "operation": "delete",
        "data": "",
        "metadata": {"blobName": name},
    })


def save_meta(name, meta):
    call(
        "POST",
        "/v1.0/state/%s?metadata.contentType=application/json" % STATE,
        [{"key": name, "value": meta}],
    )


def delete_meta(name):
    call("DELETE", "/v1.0/state/%s/%s" % (STATE, name))


def list_meta(limit):
    # The state query API is alpha: the endpoint is v1.0-alpha1.
    body = {
        "filter": {},
        "sort": [{"key": "uploadedAt", "order": "DESC"}],
        "page": {"limit": limit},
    }
    result = json.loads(call("POST", "/v1.0-alpha1/state/%s/query" % STATE, body))
    return [item.get("data") or {} for item in result.get("results", [])]
