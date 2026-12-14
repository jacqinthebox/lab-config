# sendfile

A small demo application for the PoC building blocks.

The app speaks only to its Dapr sidecar. It imports no cloud SDK and
holds no connection strings. Which cloud runs behind the sidecar is a
matter of the Dapr components the platform provisions.

## What it demonstrates

| Building block  | Dapr API used by the app                   |
| --------------- | ------------------------------------------ |
| object-storage  | output binding `files`, blob create/delete |
| postgresql      | state store `statestore`, save and query   |
| secret-store    | secret store `secretstore`, get secret     |

The secret is `max-upload-bytes`, the upload limit. The page shows
whether Key Vault and PostgreSQL are reachable, so one look tells you
which part of the chain works.

## Files

- `src/backend/`: the backend. A FastAPI JSON API over Dapr.
  `dapr.py` is the sidecar client, `main.py` the server,
  `requirements.txt` pins the two dependencies.
- `src/ui/`: the UI. Static HTML, CSS and JavaScript. It talks only to
  the backend API.
- `src/Dockerfile`: builds backend and UI into one image.
- `app.bicep`: the application on a Radius environment (scenario B and
  C). Uses the edge Bicep types, pinned by digest in
  `bicepconfig.json`. The Dapr components use the legacy
  `Applications.Dapr` types, because the edge control plane does not
  register the new `Radius.Dapr` namespace yet.
- `components/components.yaml`: the Dapr components as plain
  Kubernetes manifests (scenario A, or any cluster without Radius).
- `k8s/workload.yaml`: the workload as plain Kubernetes objects.

## Prerequisites

- A Kubernetes cluster with the Dapr control plane installed.
- The three building blocks provisioned: in scenario A through
  `examples/crossplane/`, in scenario B and C through `app.bicep`.
- In the vault of the secret-store block:
  - secret `max-upload-bytes`, an integer
  - secret `pg-credentials`, key `connectionString`, pointing at the
    PostgreSQL server of the database block
- Fill the placeholders in `components/components.yaml`: account name,
  container, vault name, and the workload identity client id.

## Build and push

```bash
cd examples/sendfile/src
docker buildx build --platform linux/amd64 \
  -t <your-registry>/sendfile:0.2.1 --push .
```

## Deploy

Scenario A, on a cluster with Flux and Crossplane:

```bash
kubectl apply -f components/components.yaml -n <namespace>
kubectl apply -f k8s/workload.yaml -n <namespace>
```

Scenario B and C, from a machine with the rad CLI:

```bash
rad deploy app.bicep -a sendfile \
  -p environment=<environment> \
  -p image=<your-registry>/sendfile:0.2.0 \
  -p keyVaultName=<vault name>
```

## Smoke test

```bash
kubectl port-forward svc/sendfile 8080:80 -n <namespace>
# open http://localhost:8080
```

Upload a file. The page then lists it with its size and upload time,
both from PostgreSQL.

## Not checked

Nothing here has run against a cluster or Azure. The Dapr HTTP API
paths and component schemas are verified against docs.dapr.io. The
Radius types in `app.bicep` are verified against
`resource-types-contrib` at commit `81f92f8`.
