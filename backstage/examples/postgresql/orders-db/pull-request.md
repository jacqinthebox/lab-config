# feat(apps): request postgresql orders-db

Branch: `backstage/postgresql-orders-db`

Requested through Backstage by `user:default/example-developer`.

- Building block: `postgresql` (`PostgreSqlDatabase.demo.platform/v1alpha1`)
- Name and namespace: `orders-db`
- Size: `M`
- Database: `orders`
- Backup retention: 10 days

Review checklist:

- [ ] The folder `gitops/overlays/aks-lab-dev-we-01/apps/orders-db` is new.
  A changed file means the name is already in use.
- [ ] `gitops/overlays/aks-lab-dev-we-01/apps/kustomization.yaml` lists
  `orders-db` under `resources`. Flux applies nothing
  without that line. Add it to this branch before the merge.

After the merge, Flux applies the request on its next reconcile.
