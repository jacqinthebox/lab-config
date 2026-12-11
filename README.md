# lab-config

The instance configuration for `lab-azurerm-platform-stack`.

- `lab.terraform.tfvars`: the input for the stack.
- `gitops/`: the Flux tree. Flux reads it from this public repo,
  `https://github.com/jacqinthebox/lab-config`, path `./gitops/overlays`.

`gitops/base` and `gitops/overlays/common` are the shared platform layers.
`gitops/overlays/aks-lab-dev-we-01/apps` holds the apps of the lab cluster.
