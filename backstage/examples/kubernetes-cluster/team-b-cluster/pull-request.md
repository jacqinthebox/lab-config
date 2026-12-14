# feat(apps): request kubernetes-cluster team-b-cluster

Branch: `backstage/kubernetes-cluster-team-b-cluster`

Requested through Backstage by `user:default/example-developer`.

- Building block: `kubernetes-cluster` (`KubernetesCluster.demo.platform/v1alpha1`)
- Name and namespace: `team-b-cluster`
- Size: `L`
- Kubernetes version: `platform default`

Review checklist:

- [ ] The folder `gitops/overlays/aks-lab-dev-we-01/apps/team-b-cluster` is new.
  A changed file means the name is already in use.
- [ ] `gitops/overlays/aks-lab-dev-we-01/apps/kustomization.yaml` lists
  `team-b-cluster` under `resources`. Flux applies nothing
  without that line. Add it to this branch before the merge.

After the merge, Flux applies the request on its next reconcile.
