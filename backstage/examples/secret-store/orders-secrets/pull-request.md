# feat(apps): request secret-store orders-secrets

Branch: `backstage/secret-store-orders-secrets`

Requested through Backstage by `user:default/example-developer`.

- Building block: `secret-store` (`SecretStore.demo.platform/v1alpha1`)
- Name and namespace: `orders-secrets`

Review checklist:

- [ ] The folder `gitops/overlays/aks-lab-dev-we-01/apps/orders-secrets` is new.
  A changed file means the name is already in use.
- [ ] `gitops/overlays/aks-lab-dev-we-01/apps/kustomization.yaml` lists
  `orders-secrets` under `resources`. Flux applies nothing
  without that line. Add it to this branch before the merge.

After the merge, Flux applies the request on its next reconcile.
