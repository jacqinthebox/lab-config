# feat(radius): add application orders

Branch: `backstage/radius-app-orders`

Requested through Backstage by `user:default/example-developer`.

- Radius application: `orders`
- File: `radius/app/orders/app.bicep`
- Image: `ghcr.io/example/orders:1.4.2`
- PostgreSQL: true
- Object storage: true
- Secret store: true

Review checklist:

- [ ] The folder `radius/app/orders` is new.
  A changed file means the name is already in use.
- [ ] No secret value is in the file. The database password is a
  `@secure()` parameter and comes in at deploy time.

Merging this pull request deploys nothing by itself. The repository
has no deployment path for Radius applications yet; see
`docs/decisions/backstage.md`, section "Not verified or open".
