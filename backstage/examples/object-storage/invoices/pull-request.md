# feat(apps): request object-storage invoices

Branch: `backstage/object-storage-invoices`

Requested through Backstage by `user:default/example-developer`.

- Building block: `object-storage` (`ObjectStorage.demo.platform/v1alpha1`)
- Name and namespace: `invoices`
- Container name: `invoices-archive`

Review checklist:

- [ ] The folder `gitops/overlays/aks-lab-dev-we-01/apps/invoices` is new.
  A changed file means the name is already in use.
- [ ] `gitops/overlays/aks-lab-dev-we-01/apps/kustomization.yaml` lists
  `invoices` under `resources`. Flux applies nothing
  without that line. Add it to this branch before the merge.

After the merge, Flux applies the request on its next reconcile.
