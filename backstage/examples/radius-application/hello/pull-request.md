# feat(radius): add application hello

Branch: `backstage/radius-app-hello`

Requested through Backstage by `user:default/example-developer`.

- Radius application: `hello`
- File: `radius/app/hello/app.bicep`
- Image: `ghcr.io/example/hello:0.1.0`
- PostgreSQL: false
- Object storage: false
- Secret store: false

Review checklist:

- [ ] The folder `radius/app/hello` is new.
  A changed file means the name is already in use.
- [ ] No secret value is in the file. The database password is a
  `@secure()` parameter and comes in at deploy time.

Merging this pull request deploys nothing by itself. The repository
has no deployment path for Radius applications yet; see
`docs/decisions/backstage.md`, section "Not verified or open".
