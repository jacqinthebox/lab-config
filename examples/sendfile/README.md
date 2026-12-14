# sendfile

Upload a file; it lands in object storage through the Dapr binding `files`.

## Building

Same convention as the Radius eshop sample: build, push to the lab registry
(ADR-0018, namespace `idp/`), then deploy `sendfile.bicep` with that tag.

```bash
cd radius/teams/sendfile/src/sendfile
az acr login -n cralzcrwe01
docker buildx build --platform linux/amd64 -t cralzcrwe01.azurecr.io/idp/sendfile:0.1.0 --push .
```
