# Radius: scenario B and scenario C

This folder holds the Radius side of the PoC from
`docs/poc-architecture-intake.md`.
It implements the building blocks of `docs/building-block-contract.md` twice:

- Scenario B: Backstage -> Radius -> Azure. Terraform recipes call Azure
  Verified Modules (AVM).
- Scenario C: Backstage -> Radius -> Crossplane -> Azure. Terraform recipes
  create a Crossplane XR and wait for it.

Target: Radius edge (the `main` branch) in the state of 2026-12-14, with
every reference pinned that can be pinned; see [Versions](#versions).

Nothing in this folder has been deployed.
Every file is checked statically only; see [Validation](#validation).
Reasons, evidence and open points are in
[the decisions document](../docs/decisions/radius.md).

## Contents

```text
radius/
  bicepconfig.json              Radius Bicep extension, edge by digest
  app/demo.bicep                one application, for B and for C
  environments/
    azure-terraform.bicep       scenario B: recipe pack + environment
    azure-crossplane.bicep      scenario C: recipe pack + environment
    azure-terraform.parameters.example.json   platform inputs, placeholders
    crossplane-rbac.yaml        scenario C: lets Radius manage the XRs
  recipes/
    terraform/<block>/          scenario B custom recipes (AVM)
    crossplane/<block>/         scenario C recipes (XR + wait)
  types/
    demo-platform.yaml          custom type Demo.Platform/kubernetesClusters
    cluster.bicep               the kubernetes-cluster block, for B and for C
    bicepconfig.json            adds the extension for the custom type
```

## Building blocks

| Block              | Radius type                        | B recipe      |
| ------------------ | ---------------------------------- | ------------- |
| postgresql         | `Radius.Data/postgreSqlDatabases`  | AVM, direct   |
| object-storage     | `Radius.Storage/objectStorage`     | custom + AVM  |
| secret-store       | `Radius.Security/secrets`          | custom + AVM  |
| kubernetes-cluster | `Demo.Platform/kubernetesClusters` | custom + AVM  |

In scenario C every block uses the recipe in `recipes/crossplane/<block>/`.
The application container (`Radius.Compute/containers`) uses the upstream
Kubernetes recipe in both scenarios, pinned to the commit that Radius edge pins,
and to its digest.

## How B and C differ

| Topic               | Scenario B               | Scenario C           |
| ------------------- | ------------------------ | -------------------- |
| Who calls Azure     | Terraform inside Radius  | Crossplane providers |
| Azure identity      | Radius workload identity | Crossplane only      |
| Terraform providers | azapi, azurerm, others   | kubernetes           |
| Platform inputs     | `recipeParameters`       | Crossplane           |
| Desired state       | Terraform state          | XR in the cluster    |
| Azure code here     | recipes and environment  | none                 |

`app/demo.bicep` and `types/cluster.bicep` are the same for both.
Only the `--environment` argument of `rad deploy` changes.

## Prerequisites

Shared:

- A cluster with the Radius edge control plane as pinned in
  `gitops/base/controllers/radius/kustomization.yaml` (chart `0.42.42-dev`,
  images by digest), and the edge `rad` CLI (`install.sh --version edge`).
  Record the output of `rad version` with every measurement.
- The Kubernetes namespaces `scenario-b` and `scenario-c`.
- A Git tag or commit SHA of this repository that holds the recipes
  (`recipesRef`).
- A way for Radius to read this private repository from Terraform `git::`
  sources. This is open, see the decisions document.
- The custom resource type registered (step 1 below).

Scenario B:

- Radius installed with `global.azureWorkloadIdentity.enabled=true`, and an
  Azure credential of kind workload identity (`rad credential register azure
  wi`). Pass its client ID as `radiusAzureClientId`. A service principal with a
  secret does not work for the `azapi` provider in this setup.
- That identity can create resources in the target resource group, can join the
  platform subnets, and can write records in the platform private DNS zones.
- The platform inputs of the contract exist: resource group, subnets, private
  DNS zones, Log Analytics workspace, and admin group.

Scenario C:

- Crossplane with the XRDs and compositions for `demo.platform/v1alpha1`
  (`PostgreSqlDatabase`, `ObjectStorage`, `SecretStore`, `KubernetesCluster`),
  built in `gitops/`.
- `environments/crossplane-rbac.yaml` applied, so the Radius service account can
  manage those XRs.
- The platform inputs configured in Crossplane, in the namespace of the
  environment.

## Deploy steps

Not run. The commands follow the Radius CLI reference (edge docs) and the
samples.

1. Register the custom type and build its Bicep extension.

   ```bash
   cd radius/types
   rad resource-type create --from-file demo-platform.yaml
   rad bicep publish-extension --from-file demo-platform.yaml \
     --target demo-platform.tgz
   ```

2. Scenario B: create the recipe pack and the environment. Copy the example
   parameter file, replace every zero GUID and name, and keep the copy out of
   Git. The file holds the platform inputs of the contract.

   ```bash
   cd radius
   cp environments/azure-terraform.parameters.example.json \
     "$TMPDIR/azure-terraform.parameters.json"
   rad deploy environments/azure-terraform.bicep \
     --parameters "@$TMPDIR/azure-terraform.parameters.json" \
     --parameters recipesRef=<tag-or-sha>
   ```

3. Scenario C: grant access, then create the recipe pack and the environment.

   ```bash
   kubectl apply -f environments/crossplane-rbac.yaml
   rad deploy environments/azure-crossplane.bicep -p recipesRef=<tag-or-sha>
   ```

4. Deploy the same application to one environment or to both.

   ```bash
   rad deploy app/demo.bicep --environment azure-terraform \
     -p databasePassword=$(openssl rand -hex 16)
   rad deploy app/demo.bicep --environment azure-crossplane \
     -p databasePassword=$(openssl rand -hex 16)
   ```

   The password is required by the resource type and is not used.
   Deploy to two Radius resource groups (`--group`) to run both at once, because
   the application name is the same.

5. Optional: the kubernetes-cluster block.

   ```bash
   cd types
   rad deploy cluster.bicep --environment azure-terraform
   ```

6. Read the outputs.

   ```bash
   rad resource show Radius.Data/postgreSqlDatabases demo-db -o json
   rad resource show Radius.Security/secrets demo-secrets -o json
   ```

   The `vaultUri` and `name` of the secret store are under
   `status.computedValues`, not under `properties`.

## Validation

Run from the repository root. Terraform must run in a scratch copy, so no
`.terraform` directory lands in the repository.

```bash
terraform fmt -check -recursive radius/recipes

cp -r radius/recipes "$TMPDIR/recipes"
for d in "$TMPDIR"/recipes/*/*/; do
  (cd "$d" && terraform init -backend=false -input=false \
    && terraform validate)
done

for f in radius/app/demo.bicep radius/environments/*.bicep; do
  az bicep build --file "$f" --stdout > /dev/null
done
```

`types/cluster.bicep` compiles only after step 1 has built `demo-platform.tgz`.
The results of the last run are in the decisions document.

## Versions

Edge has no version number, so every pin below is a commit or a digest.
The decisions document (D11) has the full list, the evidence, and what still
floats.

- Radius control plane: chart `0.42.42-dev` (the edge chart; a moving tag,
  digest `sha256:9ba8d969...` on 2026-12-14) with the eight Radius images pinned
  by digest to the build of radius commit
  `f30f4c8c1accb512573d6f9532b2c6c2865c16ce`.
- Bicep extension:
  `br:ghcr.io/radius-project/bicep-types-radius@sha256:08c7f57d...`, the tag
  `edge` on 2026-12-14, built from the same commit. It needs
  `experimentalFeaturesEnabled.ociEnabled`, so `az bicep build` prints a warning
  about an experimental feature.
- Resource type schemas: `radius-project/resource-types-contrib` at the commits
  that Radius edge pins, `900d7f4` (Data, Storage) and `581148d` (Compute,
  Security). They equal `main` at `81f92f8` for the types used here.
- Containers recipe: `ghcr.io/radius-project/kube-recipes/containers`, tag
  `581148d94d2fc6a29371db487b52cf69ee6305ae`, pinned by digest
  `sha256:371fd884...`.
- Samples used as the model: branch `edge` at `1ebbe80`.
- AVM Terraform modules: PostgreSQL 0.3.0, Storage Account 0.11.0, Key Vault
  0.13.2, AKS 0.9.0.
- Terraform: 1.17.3 inside Radius edge and for validation. Providers: azapi
  2.14.0, azurerm 4.81.0, random 3.9.1, time 0.14.2, kubernetes 3.6.0.

To move to a newer edge: read the new digests of the tag `edge`, change them in
the kustomization and in both `bicepconfig.json` files, check
`deploy/manifest/defaults.yaml` for a new containers recipe commit, and run the
validation above again.
