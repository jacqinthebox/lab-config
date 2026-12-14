# Radius decisions: scenario B and scenario C

Scope: everything under `radius/`.
Date of the checks: 2026-12-14.
Target: Radius edge (the `main` branch), not release 0.62; see D11.
Nothing was deployed: no cluster, no Radius control plane and no Azure access
were available.
"Verified" below means "read in the upstream source at a pinned revision" or
"passed a static check that was run".
It never means "seen working".

## Sources and revisions

Local read-only clones, plus the registry on the check date:

- `radius-project/radius`, branch `main`, commit
  `f30f4c8c1accb512573d6f9532b2c6c2865c16ce` (2026-12-12). The published edge
  artifacts were built from this same commit: the images `ucpd`, `dynamic-rp`,
  `applications-rp`, `controller`, `bicep` and `pre-upgrade` with tag `edge`,
  the Bicep extension `bicep-types-radius:edge` and the `rad` CLI `edge` all
  carry it as their revision. This source is the reference for behavior.
- `radius-project/resource-types-contrib`, branch `main`, commit
  `81f92f80065f05ddeca8dffe49da79ba475062a3` (2026-12-11). Radius edge does not
  register `main`: `deploy/manifest/defaults.yaml` pins `Radius.Data` and
  `Radius.Storage` to `900d7f49d5883cfd158b6846a64cdb670e22c966` (tags
  `Radius.Data/v0.5.0`, `Radius.Storage/v0.3.0`) and `Radius.Compute` and
  `Radius.Security` to `581148d94d2fc6a29371db487b52cf69ee6305ae` (tags
  `Radius.Compute/v0.5.0`, `Radius.Security/v0.3.0`). For the four type files
  used here, those pins and `main` are identical (`git diff` is empty).
- `radius-project/samples`, branch `edge`, commit
  `1ebbe80c9ca6164b6a53aa8e4b973f1052ac7109` (2026-12-14).
- `radius-project/docs`, branch `edge`, commit
  `a0bba51ab2ae8c55bccfcc112f60a7eef3a08d77` (2026-12-11), plus the pages under
  <https://docs.radapp.io/latest/>.
- AVM Terraform modules, downloaded at the tag:
  `avm-res-dbforpostgresql-flexibleserver` v0.3.0,
  `avm-res-storage-storageaccount` v0.11.0, `avm-res-keyvault-vault` v0.13.2,
  `avm-res-containerservice-managedcluster` v0.9.0.

The first version of this document targeted release 0.62.0 (radius tag
`v0.62.0`, resource-types-contrib commit
`0c3eaf14e7acc074420e78fda4d66c51541a8145`, samples and docs branch `v0.62`).
Every claim below was checked again against the edge revisions; "Differences
between 0.62 and edge" lists what changed.

Where the docs and the source disagree, the source wins.
Two such cases matter here, on edge as on 0.62:

- The docs say a context expression supports "a single-level ternary". The
  source (`pkg/recipes/paramresolver/doc.go`) defines a right-associative
  ternary and shows a nested example. The PostgreSQL size mapping uses a nested
  ternary.
- The docs say a missing context path "resolves to an empty string". The source
  says an unknown path or a null result fails the resolution with an error.

## Differences between 0.62 and edge

Changes that touched files in `radius/`:

- Bicep extension: `br:biceptypes.azurecr.io/radius:0.62` became
  `br:ghcr.io/radius-project/bicep-types-radius`, with
  `experimentalFeaturesEnabled.ociEnabled` (samples `bicepconfig.json`). Both
  `bicepconfig.json` files changed.
- `Radius.Storage/objectStorage` gained the read-only properties `protocol`,
  `region` and `awsIamPolicy`. The contract output `protocol` is now a real
  property. Comments in both object-storage recipes changed; the code did not.
- Containers recipe: the commit that Radius pins for `Radius.Compute` moved from
  `0c3eaf1` to `581148d`. The pin in both environment files changed, and it now
  includes the digest. The recipe gained a `serviceAccountName` parameter; it is
  not used here.
- Terraform inside Radius: 1.16.5 became 1.17.3
  (`pkg/recipes/terraform/version.go`), the version used for validation here.
  Comments in every `terraform.tf` changed.
- `rad` CLI: the edge build was used to build the custom type extension.

Checked and unchanged between `v0.62.0` and `f30f4c8c1` (`diff` of the files is
empty or does not touch the behavior used):

- `typespec/Radius.Core/recipePacks.tsp`, `environments.tsp`,
  `terraformSettings.tsp`, `applications.tsp`: no difference. API version
  `2025-08-01-preview` everywhere.
- Terraform provider configuration (`providers/types.go`, `azure.go`,
  `kubernetes.go`) and `config.go`: no difference. azapi is still not
  configured.
- `configloader/environment.go` (parameter merge, no Git credential bridge): no
  difference.
- `paramresolver` and `recipecontext`: only `context.aws.resourceNameHash` was
  added.
- `dynamicrp/backend/processor/dynamicresource.go`: the rule "copy a value only
  when the type declares it" is unchanged.
- `Radius.Data/postgreSqlDatabases`: `extensions` and `serverSettings` were
  added; `username` and `password` are still required and `backupRetentionDays`
  still does not exist.
- `Radius.Security/secrets`, `Radius.Compute/containers` and the upstream Key
  Vault recipes: no difference.
- Samples `sosedoff-pgweb`, `drakkan-sftpgo` and `radius-project-samples-demo`:
  only `bicepconfig.json` differs between `v0.62` and `edge`.
- The `dynamic-rp` ClusterRole gained a rule for HorizontalPodAutoscalers and
  still has none for `demo.platform`.

## Decisions

### D1. Use the resource types as Radius edge registers them

- Choice: write `app/demo.bicep` and the recipes against the schemas that the
  edge control plane registers: the commits in `deploy/manifest/defaults.yaml`
  at radius `f30f4c8c1`.
- Why: the control plane embeds those files
  (`deploy/manifest/built-in-providers/self-hosted/`); it does not read
  resource-types-contrib `main` at run time. On the check date the pins and
  `main` are identical for the four types used here.
- Alternative rejected: treat resource-types-contrib `main` as the truth. It can
  run ahead of what the images contain.
- Trade-off: when upstream moves a pin, the next edge image changes the schemas
  without a version number. The image digests in D11 keep that from happening
  unnoticed.

### D2. PostgreSQL in scenario B: the AVM module as a direct recipe

- Choice: the recipe pack points `Radius.Data/postgreSqlDatabases` at
  `Azure/avm-res-dbforpostgresql-flexibleserver/azurerm:0.3.0`, with
  `parameters` and `outputs`, and no wrapper module. This is the pattern of the
  docs page "existing modules as recipes" and of the sample
  `sosedoff-pgweb/env-azure.bicep` (which uses the Bicep AVM module).
- Why: the module alone covers the block. The name comes from
  `context.azure.resourceNameHash`, the SKU and storage from a ternary on
  `size`, and every baseline item is a module variable. The earlier custom
  recipe in this repository is removed: it created a subnet and a private DNS
  zone, which the contract forbids.
- Alternative rejected: a custom wrapper recipe as for the other blocks. It is
  the fallback if the open point below fails.
- Trade-off 1: the module default for `high_availability` is `ZoneRedundant`,
  which a burstable SKU does not support. The pack passes `null`. It is not
  verified that a null survives the path from Bicep to the generated Terraform
  configuration.
- Trade-off 2: a direct module has no place for an exact provider pin. Terraform
  picks the newest provider that fits the module constraints (`azurerm ~> 4.12`,
  `azapi ~> 2.12`, `random ~> 3.6`). A custom recipe can pin exactly, see D9.
- Trade-off 3: `recipeParameters` on the environment replace pack parameters key
  by key, without a deep merge. The `tags` map is therefore built in one place,
  in the environment.

### D3. Other blocks in scenario B: custom recipes around AVM

- Choice: `recipes/terraform/object-storage`, `secret-store` and
  `kubernetes-cluster` are small Terraform modules that declare `context`, call
  the AVM module and return `result`.
- Why, per block:
  - object-storage: the module output `fqdn` is a map of host names, the type
    wants a URL in `endpoint`, and the contract wants the literal `protocol`. An
    `outputs` mapping can only name a module output; it cannot build a string or
    supply a literal.
  - secret-store: the recipe must reject secret values (D6). A direct module
    would drop them without an error.
  - kubernetes-cluster: the size maps to a node size and a node count inside a
    nested object, and `apiServer` is a URL built from the FQDN.
- Alternative rejected: the upstream Azure entries. The sample environments and
  the `azure-aks` pack on `main` provision PostgreSQL and object storage with
  `passwordAuth: 'Enabled'`, `publicNetworkAccess: 'Enabled'`, `defaultAction:
  'Allow'` and an account key as output. That
  conflicts with the baseline.
- Trade-off: three modules to maintain (417 lines of HCL in three modules), and
  a Git reference to a private repository (see
  Prerequisites).

### D4. Scenario C: one Terraform recipe per block that creates the XR

- Choice: each recipe in `recipes/crossplane/<block>` creates one
  `demo.platform/v1alpha1` XR with `kubernetes_manifest`, waits for the
  condition `Ready=True`, reads the XR again with the data source
  `kubernetes_resource`, and returns `status.*` as `result.values`.
- Why Terraform and not a Bicep recipe: the task fixes Terraform with
  `kubernetes_manifest`; Radius configures the `kubernetes` provider itself with
  in-cluster credentials, so the recipe needs no provider block and no secret.
- Why a separate data source: the outputs must come from a read that happens
  after the wait. `depends_on` guarantees that order by construction. Reading
  `kubernetes_manifest.this.object.status` may be enough, but that was not
  verified.
- XR name: `<resource name>-<8 hex of sha256(resource ID)>`, lower case. Two
  applications in one namespace can use the same resource name without a
  collision.
- Trade-off 1: platform inputs do not pass through Radius in scenario C, because
  the fixed XR interface has developer fields only. They live in Crossplane.
  This deviates from the contract sentence that B and C read them from the
  Radius environment. The only platform input that Radius passes is
  `backupRetentionDays` (D5).
- Trade-off 2: two control loops. Radius runs Terraform once and waits (default
  30 minutes for PostgreSQL, 60 for the cluster, 15 for the others); Crossplane
  keeps reconciling. Drift repair happens in Crossplane, not in Radius.
- Trade-off 3: `kubernetes_manifest` needs the CRD at plan time, so the XRDs
  must exist before the first deploy.

### D5. PostgreSQL authentication and inputs

- Choice: keep the built-in type, as the contract says. `username` and
  `password` are required by the schema, so `app/demo.bicep` sets them. No
  recipe uses them: B does not map them to the module and sets
  `password_auth_enabled: false`; C does not copy them into the XR. The server
  is Entra ID only in both scenarios.
- `backupRetentionDays` is not a property of the type, so it cannot be a
  developer input. It is a recipe parameter of the environment with default 10.
- Why: the baseline wins over the type. Enabling password authentication, as the
  sample does, breaks "local authentication off".
- Alternative: a custom type, for example `Demo.Platform/postgreSqlDatabases`,
  with `size`, `database` and `backupRetentionDays` and without credentials. It
  matches the contract exactly. It costs the upstream type and its
  documentation, and the platform team owns one more schema. Not built, because
  the contract fixes the built-in type.
- Trade-off: the developer must supply two values that do nothing, and one
  contract input is missing. See the scorecard findings.

### D6. Secret store: `Radius.Security/secrets` with a vault-only recipe

- Choice: keep `Radius.Security/secrets`, as the contract says. Each secrets
  resource gets its own Key Vault (B: AVM module; C: `SecretStore` XR). The
  recipes store no values. `data` is required by the schema, so the application
  passes `data: {}`; the recipes fail with a clear message when `data` is not
  empty.
- Why no values: the vault has public access off. Writing values from the recipe
  needs a data-plane role and a private network path from the Radius control
  plane to every vault, which gives the deployment identity read and write
  access to all application secrets. In C the XR has no field for values at all.
  B and C must behave the same.
- Alternative 1: write `data` into the vault in B, as the upstream recipe does.
  Rejected for the reasons above and because C cannot do it.
- Alternative 2: a custom type, for example `Demo.Platform/secretStores`, with
  no required input and with `vaultUri` and `name` as read-only properties. This
  is the only way to give the application the outputs of the contract (see
  answer 2). Not built, because the contract fixes the built-in type. It is the
  recommended change to the contract.
- Trade-off: with the built-in type the outputs are not usable from Bicep, and
  the type name says "secrets" while the block is a vault.

### D7. Recipe outputs follow the type, the rest is a finding

- Choice: every recipe returns all outputs of the contract in `result.values`.
- Fact: Radius copies a value to `properties` only when the type declares a
  property with that name; other values stay in `status.computedValues`
  (`pkg/dynamicrp/backend/processor/dynamicresource.go`, function
  `addComputedValuesToResourceProperties`).
- Effect on edge: `protocol` (object-storage) is a property. `vaultUri` and
  `name` (secret-store) are not: a Bicep reference to them fails with BCP053,
  checked with `az bicep build`, and connections do not inject them.

### D8. Kubernetes cluster as a custom type

- Choice: `types/demo-platform.yaml` defines `Demo.Platform/kubernetesClusters`
  (`size`, `kubernetesVersion`; read-only `apiServer`, `oidcIssuerUrl`).
  `types/cluster.bicep` uses it without `application`, so the cluster belongs to
  the environment. Recipes: `recipes/terraform/kubernetes-cluster` and
  `recipes/crossplane/kubernetes-cluster`. They sit with the other recipes, not
  under `types/`, so every recipe source has the same path pattern.
- Why a separate file and not `app/demo.bicep`: a cluster outlives an
  application, and `rad application delete` deletes "the specified Radius
  Application and its associated resources" (CLI reference, edge docs).
- Finding: the fit is poor. Radius models what an application needs. A cluster
  is a platform resource: the Kubernetes provider of an environment is a
  namespace only (`ProvidersKubernetes` in `environments.tsp`), so a new cluster
  is not a deployment target by itself, the recipe takes minutes to tens of
  minutes,
  and several inputs of a real cluster are platform inputs that the contract
  does not have (see "Not verified or open").
- Trade-off: one more schema and a Bicep extension to build and distribute (`rad
  bicep publish-extension`).

### D9. Pins

The rule is "no floating reference where a pin is possible". D11 lists what is
pinned to what.

- Containers recipe:
  `ghcr.io/radius-project/kube-recipes/containers:581148d94d2fc6a29371db487b52cf69ee6305ae@sha256:371fd884c10131e28b595d76b4109022d8357969ffd846740c9b21a9487e80ec`.
  Radius parses a recipe source as an OCI reference, and "for
  repository:tag@digest the digest wins" (`pkg/rp/util/registry.go`,
  `parseTemplatePath`). So an OCI recipe can be pinned by digest.
- Custom recipes: exact provider versions in `required_providers`. Radius
  generates its own root module and calls the recipe as a child module
  (`pkg/recipes/terraform/config/config.go`); Terraform reads a lock file only
  in the root module. The committed `.terraform.lock.hcl` files therefore
  document the validation run and do not pin anything at run time.
- AVM modules: exact registry versions.
- Recipe sources in this repository:
  `git::https://<repo>.git//radius/recipes/...?ref=${recipesRef}`. `recipesRef`
  has no default, so a deploy cannot fall back to a branch. No file in `radius/`
  has a Git source on an upstream repository.
- Demo image: upstream publishes `ghcr.io/radius-project/samples/demo` with the
  tag `latest` and run-number tags only. The application pins the digest that
  `latest` had on the check date.
- Bicep extension: pinned by digest, see D11.

### D10. Azure settings for the azapi provider

- Choice: the scenario B environment references a
  `Radius.Core/terraformSettings` resource that sets `ARM_USE_OIDC`,
  `ARM_USE_CLI`, `ARM_CLIENT_ID`, `ARM_TENANT_ID`, `ARM_SUBSCRIPTION_ID` and
  `ARM_OIDC_TOKEN_FILE_PATH` for the Terraform process. None is a secret. The
  values repeat what Radius sets for `azurerm` with a workload identity
  credential, including the token path
  `/var/run/secrets/azure/tokens/azure-identity-token`
  (`pkg/recipes/terraform/config/providers/azure.go`).
- Why: see answer 3. Radius adds the `env` map to the environment of the
  Terraform process (`pkg/recipes/terraform/execute.go`, `prepareExecution`).
  The client ID is explicit because the chart does not annotate the `dynamic-rp`
  service account with a client ID, so the workload identity webhook has none to
  inject.
- Alternative rejected: avoid AVM and write plain `azurerm` resources. It
  removes the azapi risk but drops the Azure Verified Modules, which the task
  requires.
- Trade-off: scenario B works only with a workload identity credential. A
  service principal secret cannot be passed this way, because `env` is a map of
  plain strings. The client ID is configured twice: in `rad credential register`
  and in the environment file.

### D11. Target Radius edge instead of 0.62

- Choice: the PoC runs on the bleeding edge of Radius (the `main` branch), in
  the state of 2026-12-14, with every reference pinned that can be pinned.
- Why: a requirement of the user.
- Trade-off: edge is a moving target with no version number and no release
  notes. Upstream overwrites the tag `edge` and the chart `0.42.42-dev` with
  every build of `main`. A PoC measurement can be compared with another one only
  when both ran on the same pins. Moving to a newer edge is a deliberate change
  of the lines below, followed by the static checks in the README.

How upstream publishes edge (`.github/workflows/build-main.yaml`,
`__build-images.yaml`, `__build-helm-chart.yaml` and
`.github/scripts/release-version.sh` at `f30f4c8c1`):

- Images: pushed with the tag `edge` only. No tag per commit exists.
- Helm chart: packaged from `deploy/Chart` with version `0.42.42-dev` and
  appVersion `edge`, and pushed to `oci://ghcr.io/radius-project/helm-chart`. No
  chart version with the name `edge` exists; `0.42.42-dev` is the edge chart.
  The default image tag of the chart is its appVersion, so chart `0.42.42-dev`
  with default values runs the `edge` images. This is the combination that
  upstream builds together, and the source default of the `rad` CLI is the same
  chart version (`pkg/version/version.go`).
- A release chart (0.63.0) with `global.imageTag=edge` is possible according to
  `values.yaml`, but it mixes templates of one commit with images of another.
  Rejected.

Pinned:

| What                    | Pinned to                                 |
| ----------------------- | ----------------------------------------- |
| Control-plane images    | digest of tag `edge`, in the HelmRelease  |
| Bicep extension         | digest of tag `edge`, in bicepconfig.json |
| Containers recipe       | commit tag plus digest                    |
| Demo image              | digest of tag `latest`                    |
| AVM modules             | registry version                          |
| Terraform providers     | exact version (custom recipes)            |
| Recipes in this repo    | `recipesRef` (tag or commit)              |

Digests on 2026-12-14:

- `ghcr.io/radius-project/ucpd:edge`:
  `sha256:8b714a97c36ea482d30994d3a68787bf003c4ed91b25a5e40423002bc1e6cadc`,
  revision `f30f4c8c1`.
- `ghcr.io/radius-project/dynamic-rp:edge`:
  `sha256:1ebb4efbe9c485abe17248461c0513dfa28c41691802e6e3b4746bab412bd940`,
  revision `f30f4c8c1`.
- `ghcr.io/radius-project/applications-rp:edge`:
  `sha256:2ff781dc67c0f99349219425bdff15a318ed6cffaa01179adf1ada12d6d641cb`,
  revision `f30f4c8c1`.
- `ghcr.io/radius-project/controller:edge`:
  `sha256:09c740670836f4f534656627f2c4996fb27200907de04d7aa1eb7df400b03de1`,
  revision `f30f4c8c1`.
- `ghcr.io/radius-project/bicep:edge`:
  `sha256:9013fd5f9c5f166604e3314e8850d4eff6d8600fb957cc04124fd6f43b329cc5`,
  revision `f30f4c8c1`.
- `ghcr.io/radius-project/pre-upgrade:edge`:
  `sha256:0abadd2b2edb1050c50cc2207cc510fd8cf7f69cc6558e2508062ba7756e10ce`,
  revision `f30f4c8c1`.
- `ghcr.io/radius-project/deployment-engine:edge`:
  `sha256:e8802a734c9e8488a5ebca49772f1cc2bc84e4553153fc85bd19fa3048b0cecb`,
  revision `5e9a2b5e7f1e` of its own repository.
- `ghcr.io/radius-project/dashboard:edge`:
  `sha256:8583979c311b2f47f55c872e80c40101d2fc3a9e8544507696a44a9d34723966`,
  revision `df12e1017e1e` of its own repository.
- `ghcr.io/radius-project/bicep-types-radius:edge`:
  `sha256:08c7f57d6a36eed14aa7f6c68f5fdd871aebc1895e02a29e107719f3a73aedce`,
  revision `f30f4c8c1`.
- `ghcr.io/radius-project/kube-recipes/containers`:
  `sha256:371fd884c10131e28b595d76b4109022d8357969ffd846740c9b21a9487e80ec` for
  the tags `581148d94d2fc6a29371db487b52cf69ee6305ae`, `edge`, `latest` and
  `0.63.0` alike.
- `ghcr.io/radius-project/rad/linux-amd64:edge` (CLI):
  `sha256:d0b8f9688916eeb1f7d4c648ce15529afa70933a2e075ac3d32bceaea1a182e9`,
  reports `edge-f30f4c8`.

How the pins are written:

- Control plane: `gitops/base/controllers/radius/kustomization.yaml` sets
  `<component>.image` to `ghcr.io/radius-project/<image>@sha256:...` for
  `controller`, `de`, `ucp`, `dynamicrp`, `rp`, `dashboard`, `bicep` and
  `preupgrade`. The chart helper `radius.image` uses a full image reference as
  it is. `helm template` of the published chart with these values rendered every
  Radius image by digest.
- Bicep extension: `br:ghcr.io/radius-project/bicep-types-radius@sha256:...`.
  The edge docs (installation, developer workstation) give this form "to pin
  exact content instead of a tag". `az bicep build` restores it.

Still floating:

- The chart `0.42.42-dev`. The lab uses a Flux `HelmRepository` and a chart
  version, which cannot hold a digest, and the task limits the change to this
  one file. On the check date the tag had digest
  `sha256:9ba8d9695b08ec4311f77d7a888af076eda7442b9a152df32a1b4ae3ba29589a`, and
  the chart equalled `deploy/Chart` at `f30f4c8c1` except for `Chart.yaml`. A
  later build can change templates while the images stay pinned. To close this,
  switch the release to a Flux `OCIRepository` with `ref.digest`; that needs a
  change outside the one file.
- Helper images in the chart, by tag: `alpine:3.23.4` (init containers).
  `bitnami/kubectl` is pinned by digest in the chart.
- The direct PostgreSQL module: provider versions inside the module constraints
  (D2).
- The `rad` CLI on a workstation: `install.sh --version edge` downloads the tag
  `edge`. Record `rad version` with every measurement.
- A digest pin does not stop upstream from deleting the content.

Not verified: that Flux installs the pre-release chart version `0.42.42-dev`
from the OCI repository as it does `0.62.0`, and that a control plane built this
way starts. Nothing was deployed.

## Answers to the six questions

### 1. Authentication for PostgreSQL

- Evidence: `Data/postgreSqlDatabases/postgreSqlDatabases.yaml` at the pin has
  `required: [environment,username,password]`. A Bicep build without them gives
  warning BCP035.
- B: the pack does not pass `administrator_login` or a password to the module,
  and the environment sets `authentication.active_directory_auth_enabled: true`,
  `password_auth_enabled: false` and the admin group in `ad_administrator`.
- C: the recipe copies only `size` and `database` into the XR.
- Alternative: a custom type without credentials (D5).
- Scorecard finding: with the built-in type, 2 of the 4 developer inputs for
  PostgreSQL have no effect, and the type cannot express "Entra ID only".
  The type `Radius.Compute/containers` has no identity property. The edge
  containers recipe has a parameter `serviceAccountName` (one account for every
  container of the environment, created without annotations); a workload
  identity still needs a federated credential, an annotation and a database role
  from outside Radius. This folder does not wire it, so the application cannot
  log in to the database with what is here.

### 2. What the upstream Key Vault recipe does

- Evidence: `Security/secrets/recipes/azure/terraform/main.tf` and
  `.../azure/bicep/azure-keyvault-secrets.bicep` at the pin.
- Both create a new Key Vault for each secrets resource. Neither uses an
  existing vault.
- Terraform recipe: access policies (`rbac_authorization_enabled = false`) for
  the deploying identity, one `azurerm_key_vault_secret` for each key in `data`,
  soft delete 7 days, purge protection off, no network rules, no diagnostic
  setting, provider `azurerm ~> 5.0`. It returns `resources` only.
- Bicep recipe: RBAC, a user-assigned identity with Key Vault Administrator, the
  secrets, and `keyVaultUri` in `result.values`.
- The `azure-aks` pack on `main` and the samples map `Radius.Security/secrets`
  to `kube-recipes/secrets`; only the `azure-aci` pack maps it to an Azure
  recipe (`azure-aci-recipes/secrets`). The Kubernetes containers recipe turns a
  secrets connection into Kubernetes Secret references
  (`kubernetes-containers.bicep`, `directSecretEnvVars`).
- Mapping to the block: the granularity fits (one vault per resource). The rest
  does not: the type needs `data` and has no `vaultUri` or `name`; the block
  needs no input and returns `vaultUri` and `name`. Neither upstream recipe
  meets the baseline. This folder keeps the type and replaces the recipe (D6).
- Side effect: an environment has one recipe per type. With the vault recipe in
  place, a recipe that returns `result.secrets` would get its managed secret
  from the vault recipe too, and a container could not read it. No recipe in
  this folder returns secrets.

### 3. Terraform providers inside Radius recipes

- Evidence: `pkg/recipes/terraform/config/providers/types.go` at `f30f4c8c1`,
  function `GetUCPConfiguredTerraformProviders`: Radius builds a provider
  configuration for `aws`, `azurerm` and `kubernetes` only. `config.go` says
  about any other required provider: "Radius doesn't generate any custom
  configuration".
- For `azurerm` Radius sets `features`, `subscription_id` and, for workload
  identity, `client_id`, `tenant_id`, `use_oidc`, `use_cli = false` and
  `oidc_token_file_path`. For `kubernetes` it sets nothing (in-cluster) or
  `config_path`.
- AVM needs more: the `terraform.tf` of the four modules requires `azapi ~>
  2.12`. Storage Account 0.11.0 requires only azapi; AKS 0.9.0 requires azapi
  and random; PostgreSQL 0.3.0 requires azapi, azurerm and random; Key Vault
  0.13.2 requires azapi, azurerm, random and time.
- Risk: without configuration, azapi uses the Azure CLI by default (`use_cli`
  defaults to true, `use_oidc` to false, per the provider documentation
  v2.14.0), which does not exist in the Radius pod. Scenario B then fails for
  every block.
- Mitigation in this folder: D10. Not verified at run time.
- Test: deploy an application that holds only the object-storage resource to
  scenario B. That block uses azapi and nothing else, so a success or an azapi
  authentication error in the log of the `dynamic-rp` pod settles the question.
- Scenario C needs the `kubernetes` provider only, which Radius configures
  itself.

### 4. Recipe for `Radius.Compute/containers`

- Choice: `ghcr.io/radius-project/kube-recipes/containers`, tag
  `581148d94d2fc6a29371db487b52cf69ee6305ae`, digest
  `sha256:371fd884c10131e28b595d76b4109022d8357969ffd846740c9b21a9487e80ec`,
  kind `bicep`, written as `repository:tag@digest`.
- Evidence: the edge samples use
  `ghcr.io/radius-project/kube-recipes/containers:latest`.
  `pkg/cli/recipepack/recipepack.go` (`resolveRecipeTag`) gives the default pack
  the tag `edge` on an edge build and, on a release build, the commit that
  `defaults.yaml` pins for the namespace; for `Radius.Compute` at `f30f4c8c1`
  that is `581148d94d2fc6a29371db487b52cf69ee6305ae`. The registry returned HTTP
  200 and the same digest for the tags
  `581148d94d2fc6a29371db487b52cf69ee6305ae`, `edge`, `latest` and `0.63.0`.
- So the pin equals what an edge control plane uses today, and it stays that way
  when `edge` moves.
- Not included: the samples also carry `Radius.Security/secrets` (Kubernetes
  recipe) and `Radius.Compute/containerImages`. Here the secrets type maps to
  the vault recipe, and the application builds no image.

### 5. Cloud-neutral developer inputs

Counted in the application files, without `environment` and `application`.

| Block              | Developer inputs               | Neutral |
| ------------------ | ------------------------------ | ------- |
| postgresql         | size, database, username,      | 4 of 4  |
|                    | password                       |         |
| object-storage     | containerName                  | 1 of 1  |
| secret-store       | data (must be empty)           | 1 of 1  |
| kubernetes-cluster | size, kubernetesVersion        | 2 of 2  |

- Total: 8 of 8 inputs are cloud-neutral. No resource group, network, Entra ID
  or SKU value appears in `app/demo.bicep` or `types/cluster.bicep`.
- Against the contract: 3 inputs are extra (`username`, `password`, `data`) and
  1 is missing (`backupRetentionDays`).
- Not an input, but relevant: the upstream type description says the Blob API
  and the S3 API need different application code. The developer input is
  neutral; the application code is not.

### 6. Reuse on a second cloud

Reusable without change:

- `app/demo.bicep` and `types/cluster.bicep`.
- The built-in types and `types/demo-platform.yaml`.
- The containers recipe, when the second cloud also runs the workload on
  Kubernetes.
- Scenario C only: all four recipes in `recipes/crossplane/` and the environment
  file apart from its name. They contain no Azure value; the only Azure word is
  in the file name of the environment.

To rewrite:

- Scenario B: the four infrastructure recipes (one pack entry and three
  modules), the `recipeParameters` and provider block of the environment, and
  the provider settings in `terraformSettings`.
- Scenario C: nothing under `radius/`. The work moves to the Crossplane
  compositions and platform configuration.

Limits:

- A Radius edge environment has provider settings for Azure, AWS and Kubernetes
  only (`typespec/Radius.Core/environments.tsp`, model `Providers`), and Radius
  configures Terraform for those three. For another cloud, such as STACKIT, a
  scenario B recipe gets its provider settings only through
  `terraformSettings.env`, which holds plain strings and no secret references.

## Verified

Format: claim; source; how it was checked.

- Radius edge pins resource-types-contrib at `900d7f4` (Data, Storage) and
  `581148d` (Compute, Security); `deploy/manifest/defaults.yaml` at `f30f4c8c1`;
  read. `git diff` between those commits and `main` is empty for the four type
  files.
- The published edge artifacts come from `f30f4c8c1`; label
  `org.opencontainers.image.revision` of the images and annotation of the Bicep
  extension, read through the registry API of ghcr.io; `rad version` of the
  edge CLI.
- PostgreSQL type: properties `size` (S, M, L), `username`, `password`,
  `database`, `initSql`, `tls`, `extensions`, `serverSettings`, read-only
  `host`, `port` with default 5432;
  `username` and `password` required; no `backupRetentionDays`;
  `Data/postgreSqlDatabases/postgreSqlDatabases.yaml` at the pin; read with `git
  show`, and `az bicep build` of a probe file gave BCP037 for
  `backupRetentionDays`.
- Object storage type: `containerName`, read-only `endpoint`, `accountName`,
  `protocol`, `region`, `awsIamPolicy`, `secrets`;
  `Storage/objectStorage/objectStorage.yaml` at the pin; read, and the probe
  file gave no diagnostic for `.properties.protocol` with the edge extension
  (it gave BCP053 with the 0.62 extension).
- Secrets type: `kind`, `data` (required, a map without a minimum size); no
  `vaultUri`; `Security/secrets/secrets.yaml` (identical at the pin and on
  `main`); read, and BCP053 for `.properties.vaultUri` in the probe file.
- Containers type: `containers.<name>.image`, `ports.<name>.containerPort`,
  `readinessProbe.httpGet.path` and `port`, `connections.<name>.source`;
  required `environment`, `application`, `containers`;
  `Compute/containers/containers.yaml` at the pin and the samples; `az bicep
  build` of `app/demo.bicep` passed without diagnostics.
- Recipe pack fields `kind`, `source`, `parameters`, `outputs`; environment
  fields `providers.azure.subscriptionId` and `resourceGroupName`,
  `providers.kubernetes.namespace`, `recipePacks`, `recipeParameters`,
  `terraformSettings`; terraformSettings field `env`;
  `typespec/Radius.Core/*.tsp` at `f30f4c8c1`; read, and `az bicep build` of
  both
  environment files passed without diagnostics.
- `recipeParameters` override pack parameters per top-level key;
  `pkg/recipes/configloader/environment.go`, `reconcileRecipeParameters`; read.
- Context expressions: nested ternary, typed results, recursion into maps and
  lists, paths `context.azure.resourceNameHash`,
  `context.azure.resourceGroup.name`, `context.resource.name`,
  `context.resource.properties.<name>`; `pkg/recipes/paramresolver/doc.go`,
  `resolver.go` and `eval.go`; read. The hash is 16 hex characters and is set
  when the environment has an Azure scope;
  `pkg/recipes/recipecontext/context.go`.
- A module that declares `context` gets the context object and no expression
  resolution; a module without it is a direct module;
  `pkg/recipes/terraform/execute.go`; read.
- Recipe context paths used in custom recipes: `resource.id`, `resource.name`,
  `resource.properties`, `runtime.kubernetes.namespace`,
  `azure.resourceGroup.id`; `pkg/recipes/recipecontext/types.go`; read. For a
  `Radius.Core` environment the namespace is the namespace of the environment;
  `pkg/recipes/configloader/environment.go`.
- Kubernetes output resource ID format
  `/planes/kubernetes/local/namespaces/<ns>/providers/<group>/<Kind>/<name>`;
  docs page "custom recipes", branch `edge`; read.
- Radius edge runs Terraform 1.17.3; `pkg/recipes/terraform/version.go` and
  `global.terraform.version` in the chart; read. The validation here used the
  same version.
- The async operation timeout of dynamic-rp is 24 hours;
  `pkg/dynamicrp/frontend/routes.go`; read. A 60 minute wait fits.
- The `dynamic-rp` ClusterRole has no rule for `demo.platform`;
  `deploy/Chart/templates/dynamic-rp/rbac.yaml`; read.
- AVM PostgreSQL 0.3.0: every parameter name in the pack and in
  `recipeParameters` is a variable of the module, and `fqdn` is an output;
  module source at the tag; a harness root module with the same arguments and
  sample values passed `terraform validate` for the three sizes. The output
  `database_name` is a sensitive map, so it is not mapped.
- AVM Storage Account 0.11.0, Key Vault 0.13.2 and AKS 0.9.0: variables and
  outputs used by the custom recipes; module sources at the tags; `terraform
  validate` of each recipe passed.
- Kubernetes provider 3.6.0 has `kubernetes_manifest` with `wait.condition` and
  `timeouts`, and the data source `kubernetes_resource` with `object`;
  `terraform validate` of the four scenario C recipes passed.
- Custom type file format; docs page "create custom Resource Types", branch
  `edge` (same text as `v0.62`); `rad bicep publish-extension` (edge CLI,
  `edge-f30f4c8`) built an extension from
  `types/demo-platform.yaml`, and `az bicep build` of `types/cluster.bicep`
  passed with it.
- Tag `581148d94d2fc6a29371db487b52cf69ee6305ae` and its digest for
  `kube-recipes/containers`; registry API of ghcr.io; HTTP 200 on the manifest.
- A recipe source may be `repository:tag@digest`; `pkg/rp/util/registry.go`,
  `parseTemplatePath`; read.
- Chart `0.42.42-dev` is the edge chart and equals `deploy/Chart` at
  `f30f4c8c1`; `helm pull` of the chart and `diff -rq` against the clone: only
  `Chart.yaml` differs (version and appVersion).
- Value names `global.azureWorkloadIdentity.enabled` and `<component>.image`;
  `deploy/Chart/values.yaml` and `templates/_helpers.tpl`; `helm template` of
  the pulled chart with the values from the kustomization rendered all eight
  Radius images by digest.
- Demo image digest
  `sha256:42e8de3b8b36605f114577b69a09d2ca8fd787703856fcd17148bba7a3ae8b15` is
  what `latest` pointed to; registry API of ghcr.io; HTTP 200 on the manifest.
- azapi settings and their environment variables; `docs/index.md` of
  `Azure/terraform-provider-azapi` at v2.14.0; read.

### Validation runs

- `terraform fmt -check -recursive radius/recipes`: exit code 0.
- `terraform init -backend=false -input=false && terraform validate` in a
  scratch copy, Terraform 1.17.3: "Success! The configuration is valid." for
  `terraform/object-storage`, `terraform/secret-store`,
  `terraform/kubernetes-cluster`, `crossplane/postgresql`,
  `crossplane/object-storage`, `crossplane/secret-store` and
  `crossplane/kubernetes-cluster`.
- `az bicep build` (Bicep 0.49.2, extension `bicep-types-radius` restored by
  digest): exit code 0 for `app/demo.bicep`,
  `environments/azure-terraform.bicep` and
  `environments/azure-crossplane.bicep`.
  The only output is the Bicep warning that the experimental feature "OCI
  registry support" is enabled.
- Probe file with the edge extension: BCP035 (warning) for missing `username`
  and `password`, BCP037 for `backupRetentionDays`, BCP053 for `vaultUri`; no
  diagnostic for `protocol`.
- `kubectl kustomize gitops/overlays/common/controllers`: exit code 0. The
  HelmRelease `radius` has chart version `0.42.42-dev` and the eight image
  digests.
- `az bicep build` of `types/cluster.bicep`: exit code 0 in a scratch copy that
  held the generated `demo-platform.tgz`. Without that file the build cannot
  resolve the extension.
- Harness for the direct PostgreSQL recipe (a root module that calls the AVM
  module with the merged pack and environment arguments, sample values for the
  expressions): `terraform validate` passed for sizes S, M and L. Terraform
  resolved azurerm 4.81.0, azapi 2.14.0 and random 3.9.1.
- `environments/crossplane-rbac.yaml`: both documents parse as YAML
  (`yamldecode` in `terraform console`). Not checked against a cluster.

`terraform validate` does not check anything that is read from `var.context`,
and it does not contact Azure or a cluster.

## Not verified or open

Marked `UNVERIFIED` in the code:

- `environments/azure-terraform.bicep`: that `high_availability: null` reaches
  the PostgreSQL module as null. If not, size S fails in Azure with a clear
  error. Fallback: a custom wrapper recipe.
- `environments/azure-terraform.bicep`: that azapi authenticates through the
  `terraformSettings` environment variables (answer 3).
- `recipes/terraform/kubernetes-cluster/main.tf`: that AKS requires the public
  FQDN when the private DNS zone mode is `none`.
- `environments/crossplane-rbac.yaml`: the service account that runs the
  recipes, the plural names of the XRDs, and the namespace of the Radius
  release.

Not marked in the code, because no single line holds them:

- No recipe has run. Every statement about run-time behavior comes from reading
  the source.
- That Radius accepts `data: {}` on `Radius.Security/secrets`. The schema has no
  minimum size.
- That a recipe pack may hold an entry for a type that is not registered yet.
  Register `Demo.Platform/kubernetesClusters` first.
- That the XR status fields have the names of the fixed interface and are filled
  when `Ready` becomes true. The XRDs are built in parallel in `gitops/`.
- That the demo image starts and answers `/healthz` without a database login.
  The upstream sample `samples/demo/app-postgresql.bicep` gives the database a
  password; with Entra ID only the image has no way to log in.
- VM sizes, PostgreSQL SKUs and PostgreSQL version 17 against the quota and
  availability of the region. The PostgreSQL
  values equal those in
  `gitops/base/building-blocks/postgresql/composition.yaml`
  as read on the check date.
- AKS on a platform subnet: the cluster identity needs rights on the subnet, and
  the outbound type depends on the routing of the landing zone. The contract has
  no input for either. The recipe uses the module defaults (system-assigned
  identity, load balancer outbound).
- Whether the Radius identity may create private endpoints in the platform
  subnet and records in the platform private DNS zones. In Azure Landing Zones a
  policy often owns the DNS records; then the recipe must not pass the zone IDs.
- Key Vault purge protection: a deleted vault keeps its name for the retention
  period, and the name derives from the Radius resource ID. Deleting and
  redeploying the same application fails in that period unless
  `isPurgeProtectionEnabled` is false.
- Authentication of Terraform `git::` sources against a private repository. The
  edge docs say that `terraformSettings` credentials are for registries and that
  Git sources use "a separate mechanism", without naming it. The source bridges
  only registry credentials for `Radius.Core` environments
  (`pkg/recipes/configloader/environment.go`).

## Prerequisites

- Radius edge as pinned in D11, with `global.azureWorkloadIdentity.enabled=true`
  and a workload
  identity credential (scenario B).
- Azure roles for that identity: create resources in the resource group, join
  the three platform subnets, and use the private DNS zones (scenario B).
- A decision on private repository access for recipes. Options, none verified: a
  mirror of `radius/recipes` that Radius can read without credentials inside the
  cluster network; a private Terraform registry (supported through
  `terraformSettings.terraformrc.credentials`); or a Git credential on the
  Radius pods through Helm values.
- A Git tag or commit for `recipesRef`.
- The namespaces `scenario-b` and `scenario-c`.
- `Demo.Platform/kubernetesClusters` registered, and its Bicep extension built
  or published.
- Scenario C: Crossplane, the four XRDs and compositions, their platform
  configuration, and `environments/crossplane-rbac.yaml`.
- Network path: none from Radius to the data plane of the services is needed,
  because no recipe writes data.

## Findings for the PoC scorecard

Facts only.

Building blocks (DO1):

- 3 of 4 blocks map to a built-in Radius type; the cluster needs a custom type.
- 2 of the 3 built-in types do not match the contract: PostgreSQL (2 extra
  required inputs, 1 missing input) and secrets (1 extra required input, 2
  outputs that are not properties).
- 2 of the 9 contract outputs of the built-in types are not properties on edge:
  `vaultUri` and `name`. On 0.62 and 0.63.0 `protocol` is missing as well; it
  came with `Radius.Storage/v0.3.0`.
- The upstream `azure-aks` pack on `main` has an Azure entry for 2 of the 4
  blocks (PostgreSQL and object storage). Both set public network access or
  `defaultAction: 'Allow'` and use a password or an account key. It has none for
  Key Vault or AKS.

Cloud neutrality (DO3):

- 8 of 8 developer inputs are cloud-neutral.
- Scenario C: 0 Azure values under `radius/`. Scenario B: all Azure values are
  in one environment file and 3 recipe modules.
- Radius edge has built-in provider settings for Azure, AWS and Kubernetes only.

Governance (DO4):

- Scenario B: tags, Entra ID only, diagnostic setting and private access are set
  in every recipe; none can be changed from the application file.
- Scenario B needs a second provider (azapi) that Radius does not configure.
- A direct module recipe cannot pin provider versions exactly; a custom recipe
  can.
- Scenario C: Radius holds no Azure credential. The baseline is enforced in
  Crossplane.
- In scenario B the Radius identity needs rights on platform network resources.

Developer experience (DO5):

- The same application file deploys to B and C; only `--environment` changes.
- The developer must pass a database password that is not used.
- A reference to `vaultUri` fails at build time.
- Connections inject `CONNECTION_<NAME>_<PROPERTY>` variables from `properties`,
  so not for `vaultUri` or `name`.

Manageability:

- Scenario B: 3 Terraform modules (417 lines of HCL) and 1 pack mapping.
  Scenario C: 4 Terraform modules of one shape (398 lines of HCL), plus the XRDs
  and compositions in `gitops/`.
- Scenario B keeps Terraform state in the Radius cluster (Kubernetes backend
  unless `terraformSettings.backend` is set).
  Scenario C keeps the desired state in the XR.
- Recipes from a private Git repository have no documented authentication path
  for `Radius.Core` environments on edge.
- The docs and the source disagree on two points of the expression
  language.

Maturity:

- All `Radius.*` types and `Radius.Core` resources used here have API version
  `2025-08-01-preview`.
- The upstream samples and packs reference recipes with the tag `latest`.
- Edge has no version number: images carry the tag `edge` only and the chart is
  `0.42.42-dev`. Reproducibility depends on digests that the user records.
- `rad bicep publish-extension` prints that it is an experimental feature.
