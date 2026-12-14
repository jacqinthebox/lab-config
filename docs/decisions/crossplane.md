# Crossplane building blocks: decisions and evidence

Scenario A of the PoC: Backstage, Crossplane, Azure. This document records
the design choices for the four building blocks, the evidence behind them,
and what is still open.

Status: built and checked offline. Nothing ran on a cluster or in Azure.
Every statement under [Verified](#verified) names its source and the check.
Everything else is listed under [Not verified or open](#not-verified-or-open).

Scope: `gitops/`, `examples/crossplane/` and `lab.terraform.tfvars`.
The interface is `docs/building-block-contract.md`.

## Decisions

### D1. One XRD per block, one composition per cloud

- Choice: each block has a cloud-neutral XRD in `<block>/xrd/` and an Azure
  composition in `<block>/azure/`. The `azure` directory includes `../xrd`,
  so one directory installs one complete block for one cloud.
- Why: the developer interface (DO3) stays in one place and no cloud detail
  leaks into it. A second cloud adds files and changes none.
- Rejected: one directory with XRD and composition together (the old
  layout). It forces a second cloud to reach into the Azure directory.
- Rejected: `<block>/azure` including `..`, as first planned. Kustomize
  refuses it: "cycle detected: candidate root ... contains visited root".
  The XRD moved one level down to `<block>/xrd/` for that reason.
  `<block>/kustomization.yaml` still builds the neutral part.
- Trade-off: one more directory level per block.

### D2. Platform inputs through one EnvironmentConfig

- Choice: the compositions load the `EnvironmentConfig` named
  `azure-platform` with function-environment-configs as the first pipeline
  step. Patches of type `FromEnvironmentFieldPath` copy the values. The
  keys are those of the contract.
- Why: the developer cannot set or override a platform value, because the
  XRD has no field for it. One file per cluster holds all Azure context.
- Rejected: platform values as XR fields with defaults. The developer can
  then override resource group, network and admin group, which breaks DO3
  and DO4.
- Rejected: values fixed in the composition. That makes the composition
  cluster-specific and blocks reuse over environments.
- Trade-off: every instance on a cluster lands in the same resource group
  and the same subnets. A second landing zone on one cluster needs a second
  `EnvironmentConfig` and a selector; the contract does not ask for that.
- Every patch from a platform value that Azure requires has
  `policy.fromFieldPath: Required`. A missing key blocks the creation of
  that resource and shows as a warning on the XR, instead of a half
  configured resource. Checked with `crossplane render`, see Verified.

### D3. The EnvironmentConfig lives in the cluster overlay

- Choice: `gitops/overlays/aks-lab-dev-we-01/configs/` holds
  `environment-config.yaml` and includes `../../common/configs/azure`. The
  Flux layer `configs` in `lab.terraform.tfvars` now points at
  `aks-lab-dev-we-01/configs`. The layer order is unchanged: controllers,
  providers, configs, apps.
- Why: resource IDs differ per cluster, so they are instance config and do
  not belong in `base/` or `common/`. Reusing the `configs` layer keeps
  four layers; the path follows base, common, cluster.
- Rejected: a fifth Flux layer for the EnvironmentConfig. It adds a layer
  and a `depends_on` edge for one object. The `EnvironmentConfig` CRD comes
  with the Crossplane core chart, so nothing forces a separate layer.
- Trade-off: each new cluster needs its own `configs` overlay directory.
- `${AZURE_TENANT_ID}` and `${AZURE_SUBSCRIPTION_ID}` come from Flux
  post-build substitution. The admin group object ID is a zero GUID
  placeholder. Resource names follow the lab stack naming
  (`rg-lab-dev-we-01`, `vnet-lab-dev-we-01`, `log-lab-dev-we-01`).

### D4. One identity and one service account for all Azure providers

- Choice: one `DeploymentRuntimeConfig` named `provider-azure` with the
  fixed service account `provider-azure`. All seven family members
  reference it. The single binding in `lab.terraform.tfvars` federates
  that service account.
- Why: the lab stack creates one managed identity per binding and federates
  it with exactly one service account. With one account per member, only
  `provider-azure-storage` could sign in. Crossplane applies the provider
  service account as a shared runtime object, so members can share it.
- Rejected: one binding per member. Seven identities, seven client IDs, but
  the `ClusterProviderConfig` holds one client ID, so it also needs seven
  provider configs and a `providerConfigRef` on every composed resource.
- Trade-off: no privilege separation between members. A compromised member
  pod holds the rights of all blocks.

### D5. Roles of the provider identity

- Choice: `Contributor` and `Role Based Access Control Administrator` on
  the lab resource group.
- Why `Contributor`: Azure has no built-in role that manages PostgreSQL
  Flexible Server. The only PostgreSQL built-in role is "PostgreSQL
  Flexible Server Long Term Retention Backup Role". The narrow set for the
  other services would be Storage Account Contributor, Key Vault
  Contributor, Network Contributor, Monitoring Contributor and Azure
  Kubernetes Service Contributor Role. `Contributor` contains all of them,
  so listing them next to it adds nothing.
- Why `Role Based Access Control Administrator`: the kubernetes-cluster
  block assigns Network Contributor on the node subnet to the cluster
  identity (D10). `Contributor` excludes `Microsoft.Authorization/*/Write`.
- Rejected: `Owner`. It adds nothing these two roles lack for the blocks.
- Rejected: `User Access Administrator`. Broader than the RBAC role.
- Trade-off: the two roles together can assign any role on the resource
  group, including Owner. This is the largest security finding of scenario
  A. See Open item O2 for the two ways to narrow it. The lab stack assigns
  roles by name on one resource group and cannot attach a condition.

### D6. Names

- Rule: `<prefix><h>`, where `<h>` is the first 20 hex characters of
  `sha256("<resourceGroupName>/<namespace>/<name>")` of the XR.
- Prefixes: `psql-`, `st`, `kv-`, `aks-`, and `pep-st` and `pep-kv-` for
  the private endpoints. Longest name: 27 characters. Storage account
  names come to 22 lowercase alphanumerics (limit 3 to 24), key vault
  names to 23 (limit 3 to 24).
- Reproduce a name:

  ```bash
  printf '%s' 'rg-lab-dev-we-01/flux-test/orders' | sha256sum | cut -c1-20
  ```

  This prints `26cbc254c50ac4bb0d05`, the same value `crossplane render`
  produced.
- Why a hash: XR names are up to 253 characters and may hold dots; Azure
  limits are 24 characters for two of the services. Patch-and-transform
  can hash and cut, but cannot shorten two inputs separately.
- Why these inputs: namespace plus name identifies a namespaced XR on one
  cluster. The resource group separates environments that reuse the same
  namespace and name, which is the normal GitOps promotion pattern.
- Why not the XR UID: a rebuilt cluster gives every XR a new UID. The
  composition would then create new, empty resources next to the existing
  ones. With the hash, the same Git content adopts the same resources.
- The composed Kubernetes objects carry the same name. Objects of
  different kinds may share a name, so one name per block is enough.
- The database name and the container name are developer inputs. They go
  to the `crossplane.io/external-name` annotation, so two instances may
  use the same database name without a clash in Kubernetes.
- Trade-off: names are not readable. The `instance` tag
  (`<namespace>.<name>`) links a resource to its XR. Two resource groups
  with the same name in different subscriptions give the same hash; for
  the globally unique services the second create then fails on "name
  taken". It does not adopt the other resource, because the provider reads
  by full resource ID.
- Trade-off: the XR identity reaches the name through
  `environment.patches` of patch-and-transform. The function source marks
  that input field as alpha. The version is pinned at v0.11.3.

### D7. IDs travel through XR status

- Choice: a composed resource writes its Azure ID to
  `status.composed.<key>` with `ToCompositeFieldPath`. The diagnostic
  setting, the private endpoint and the role assignment read it with
  `FromCompositeFieldPath` and `policy.fromFieldPath: Required`.
- Why: patch-and-transform cannot read one composed resource from another.
  `Required` keeps the dependent resource out of the desired state until
  the ID exists.
- Rejected: function-go-templating. It reads observed resources directly,
  but adds a third function and a template language for four values.
- Where the upstream type has a reference, the composition uses it instead:
  `serverIdSelector`, `serverNameSelector` and `storageAccountIdSelector`
  with `matchControllerRef: true`.
- Trade-off: dependent resources appear one reconcile later. The XRD
  status carries `composed`, a string map outside the contract. The
  function ignores `Required` once the resource exists; that is upstream
  behavior.

### D8. Constant outputs through annotations

- Choice: `status.port` (5432) and `status.protocol` (`azureBlob`) come
  from an annotation on the composed resource (`demo.platform/port`,
  `demo.platform/protocol`), copied with `ToCompositeFieldPath`.
- Why: patch-and-transform has no patch type that writes a literal.
- Rejected: a default in the XRD status schema. The XRD is cloud-neutral
  and `azureBlob` is not.
- Trade-off: the outputs appear only after the server or account exists.
  `status.port` is an integer, the others are strings.

### D9. Baseline per block (DO4)

- Tags: platform tags, plus `building-block` (fixed per composition) and
  `instance`. The merge keeps the `building-block` value if a platform tag
  has the same key. Tags go on every composed resource that has tags in
  Azure: server, storage account, vault, cluster and private endpoints.
  Database, container, administrator, diagnostic setting and role
  assignment have no tags field.
- Identity:
  - postgresql: Entra ID on, password off, the admin group as Entra
    administrator.
  - object-storage: shared key off, local users off, anonymous blob access
    off, OAuth as default.
  - secret-store: Azure RBAC instead of access policies.
  - kubernetes-cluster: Entra ID with Azure RBAC, local accounts off, the
    admin group as cluster admin.
- Logging: one diagnostic setting per block to the workspace. Categories:
  `PostgreSQLLogs`; `StorageRead`, `StorageWrite` and `StorageDelete` on
  the blob service; `AuditEvent`; `kube-audit-admin` and `guard`.
- Network: public network access off on all four. PostgreSQL uses VNet
  injection with the delegated subnet and zone. Storage and Key Vault get
  a private endpoint with a DNS zone group in the central zone. AKS is a
  private cluster, see D10.
- Fixed values that are not in the contract, chosen as the plainest valid
  setting: PostgreSQL 17, storage auto grow on; StorageV2, Standard, LRS,
  TLS 1.2; Key Vault `standard`, purge protection on; AKS Azure CNI
  overlay, OIDC issuer and workload identity on.
- Sizes:

  | Size | PostgreSQL SKU and storage     | AKS system pool       |
  | ---- | ------------------------------ | --------------------- |
  | S    | `B_Standard_B1ms`, 32 GiB      | 1 x `Standard_D2s_v5` |
  | M    | `GP_Standard_D2ds_v5`, 128 GiB | 3 x `Standard_D4s_v5` |
  | L    | `GP_Standard_D4ds_v5`, 256 GiB | 3 x `Standard_D8s_v5` |

- `backupRetentionDays` is limited to 7 to 35 in the XRD. That is the
  Azure range. A cloud with another range must narrow it in its
  composition or the XRD limit must change.
- Trade-off: the blocks do not assign data plane roles. With keys and
  access policies off, a workload reaches the storage account or the vault
  only after someone grants it a role. See Open item O4.

### D10. AKS: private cluster without a private DNS zone

- Choice: `privateClusterEnabled: true`, `privateDnsZoneId: None` and
  `privateClusterPublicFqdnEnabled: true`. A system-assigned identity, plus
  a role assignment of Network Contributor on the node subnet.
- Why no zone: the contract has no DNS zone for the API server, and a
  block must not create one. `System` lets AKS create a zone per cluster in
  the node resource group. `None` creates no zone; the public FQDN then
  resolves to the private address.
- Why the role assignment: Microsoft documents that the cluster identity
  needs Network Contributor on the subnet of a custom VNet, and that the
  Azure CLI adds it for a system-assigned identity while other clients do
  not.
- Rejected: a user-assigned identity made by the block. It needs the
  managedidentity provider member, two more resources and the same role
  assignment rights.
- Trade-off: the private address of the API server is visible in public
  DNS. The role assignment is the only reason for D5's second role.

### D11. Second cloud

- Where: `<block>/<cloud>/composition.yaml` plus a `kustomization.yaml`
  that lists `../xrd` and the composition, the same as `azure/`. Then
  `gitops/base/configs/crossplane/<cloud>/kustomization.yaml` lists the
  four `<block>/<cloud>` directories and that cloud's provider config. The
  `example-cloud` placeholders stay as they are for this.
- Selection: a cluster gets the configs layer of one cloud, so each XRD
  has one composition and Crossplane selects it without input. If one
  cluster serves two clouds, set `spec.defaultCompositionRef` on the XRD in
  the cluster overlay. The compositions carry the label
  `demo.platform/cloud` for selectors. The developer never selects a cloud.
- The second composition reads its own `EnvironmentConfig`. The XRD,
  the examples and the Backstage or Radius side do not change, as long as
  the outputs keep their names. `status.protocol` tells a consumer which
  object storage API it gets.

### D12. Example instances stay out of Flux

- Choice: `examples/crossplane/` holds one XR per block. The placeholder XR
  left the apps overlay.
- Why: an XR with placeholder IDs in a live overlay creates failing
  resources on every sync.

## Verified

Each line: claim, source, how it was checked. Upstream files were fetched
at the pinned tag and searched. Scratch copies are not in the repo.

### Verified API groups, kinds and fields

- Tag `v2.8.0` exists in `crossplane-contrib/provider-upjet-azure`.
  Check: `git ls-remote --tags`.
- Kinds and groups, all `v1beta1`, namespaced: `FlexibleServer`,
  `FlexibleServerDatabase`, `FlexibleServerActiveDirectoryAdministrator`
  (`dbforpostgresql.azure.m.upbound.io`); `Account`, `Container`
  (`storage`); `Vault` (`keyvault`); `KubernetesCluster`
  (`containerservice`); `PrivateEndpoint` (`network`);
  `MonitorDiagnosticSetting` (`insights`); `RoleAssignment`
  (`authorization`). Source: `examples-generated/namespaced/` and
  `package/crds/` at `v2.8.0`.
- Every field the compositions set, and every `status.atProvider` field
  they read, exists. Source: `apis/namespaced/<service>/v1beta1/zz_*_types.go`
  and the CRDs in `package/crds/` at `v2.8.0`. Check: the rendered
  resources pass `crossplane beta validate` against those CRDs (15 of 15);
  simulated observed resources with the status fields pass too (7 of 7).
  A control with one wrong field name fails as expected.
- Field names that differ from older notes in this repo:
  `publicNetworkAccessEnabled` (boolean) on `FlexibleServer`, not
  `publicNetworkAccess`. The administrator requires `tenantId`. Single
  blocks such as `authentication` and `defaultNodePool` are objects, not
  lists.
- `providerConfigRef` defaults to kind `ClusterProviderConfig`, name
  `default`. Source: the CRDs. So the compositions do not set it.
- `matchControllerRef` exists on the selectors used. Source: the CRDs.
- `storageUseAzureAD` exists on `ClusterProviderConfig`. Source:
  `apis/namespaced/v1beta1/types.go` and the CRD.
- External names: database and container take their Azure name from the
  external name; the storage container ID is built from
  `storage_account_id` when no account name is set. Source:
  `config/externalname.go` at `v2.8.0`.
- The provider builds on Terraform provider azurerm 4.81.0. Source:
  `Makefile` at `v2.8.0`.

### Verified packages

- Provider packages at `v2.8.0` on ghcr: storage, dbforpostgresql, network,
  keyvault, containerservice, insights (given) and authorization. Check:
  registry manifest request returns 200; a made-up tag returns 404.
- `ghcr.io/crossplane-contrib/function-environment-configs:v0.9.3` exists
  and is a Crossplane package. Check: manifest 200; the image layers carry
  the `io.crossplane.xpkg` annotation.
- Crossplane chart `2.4.3` exists in `charts.crossplane.io/stable`.

### Verified function behavior

- Patch types, `policy.fromFieldPath: Required`, `policy.toFieldPath:
  MergeObjects`, combine, and the string transforms `Format`, `Convert`
  (`ToSha256`) and `Regexp`. Source: `input/v1beta1/resources_patches.go`,
  `resources_transforms.go`, `patches.go`, `transforms.go` and `fn.go` of
  function-patch-and-transform `v0.11.3`.
- `Required` blocks creation for patches from the XR and from the
  environment, and is ignored once the resource exists. Source: `fn.go`
  and `patches.go` (`ToComposedResource`).
- `environment.patches` copies XR fields to the environment before the
  resource patches run, and is marked alpha. Source: `fn.go`,
  `input/v1beta1/resources.go`.
- The four compositions render. Check: `crossplane render` (CLI v2.1.0)
  with both functions built from source at the pinned tags (`v0.11.3`,
  `v0.9.3`) and run locally, plus the lab `EnvironmentConfig` with zero
  GUIDs. Result per block, first pass and the pass with observed resources
  and XR status fed back:
  - postgresql: 3, then 4 composed resources
  - object-storage: 2, then 4
  - secret-store: 1, then 3
  - kubernetes-cluster: 1, then 3
  - no fatal results; the first pass warns only about the `Required`
    patches that wait for an ID.
- The XR status after the last pass holds all contract outputs: `host`,
  `port` (integer 5432), `database`; `endpoint`, `accountName`,
  `containerName`, `protocol`; `vaultUri`, `name`; `apiServer`,
  `oidcIssuerUrl`. The source values were simulated, not from Azure.
- Without the `EnvironmentConfig` the render stops with a fatal result.
  Without `network.postgresSubnetId` the server is not created.
- Sizes M and L and `kubernetesVersion` render to the mapped values.

### Verified Crossplane and Flux behavior

- XRD `apiextensions.crossplane.io/v2` with `scope: Namespaced`,
  `defaultCompositionRef`, `EnvironmentConfig` as
  `apiextensions.crossplane.io/v1beta1`. Source: `crossplane/docs`,
  `content/master/composition/`.
- The four example XRs pass `crossplane beta validate` against the XRDs.
  A control with an old field (`resourceGroupName`), a wrong size and an
  upper case database name fails on all three.
- Providers can share a service account. Source: Crossplane `v2.4.3`,
  `internal/controller/pkg/runtime/runtime_provider.go`, function
  `applySA`: "creates/updates a ServiceAccount as a shared runtime object".
- Flux substitutes only `${var}`. The regular expressions and `%s` formats
  in the manifests hold no such pattern. Source: kustomize-controller
  `docs/spec/v1/kustomizations.md`.
- Every overlay and block directory builds. Check: `kubectl kustomize` on
  22 directories, see the list in the hand-over. The controllers overlay
  also builds in a scratch copy with the Crossplane line enabled; the
  result holds the `crossplane` HelmRelease and one `crossplane-system`
  namespace.

### Verified Azure facts

- No built-in role manages PostgreSQL Flexible Server; `Contributor`
  excludes `Microsoft.Authorization/*/Write`. Source: `built-in-roles.md`
  and `built-in-roles/databases.md`, `privileged.md` in
  `MicrosoftDocs/azure-docs`.
- The AKS cluster identity needs Network Contributor on a custom subnet;
  only the Azure CLI assigns it for a system-assigned identity. Source:
  <https://learn.microsoft.com/en-us/azure/aks/configure-kubenet>.
- `--private-dns-zone none` creates no zone; a private cluster may keep a
  public FQDN. Source:
  <https://learn.microsoft.com/en-us/azure/aks/private-clusters>.
- Log categories. Sources: the Azure Monitor supported-logs reference for
  `Microsoft.Storage/storageAccounts/blobServices`, `Microsoft.KeyVault/vaults`
  and `Microsoft.ContainerService/managedClusters`; for PostgreSQL
  <https://learn.microsoft.com/en-us/azure/postgresql/monitor/how-to-configure-and-access-logs>.
- Private endpoint subresources and zones: `blob` with
  `privatelink.blob.core.windows.net`, `vault` with
  `privatelink.vaultcore.azure.net`. Source:
  <https://learn.microsoft.com/en-us/azure/private-link/private-endpoint-dns>.
- Lab stack: one identity per binding, one federated subject, roles on the
  lab resource group, no PostgreSQL subnet, no private endpoint subnet, no
  private DNS zones. Source: `main.workload_identity.tf`, `main.flux.tf`
  and `main.network.tf` of `lab-azurerm-stack-aks`.

## Not verified or open

Nothing was applied. No reconcile, no Azure call, no Flux sync. The items
below are the known risks, in order of weight.

- O1. Storage account with public network access off. The azurerm 4.81.0
  storage account resource calls the storage data plane on create and
  read (`storage_account_resource.go`, guarded by `data_plane_available`).
  On create it polls the blob service before the private endpoint exists.
  On read it calls the queue service, which has no private endpoint here.
  A 403 from those calls is not treated as a connection error. The
  provider config type does not expose `data_plane_available`. The
  `Account` will likely fail or stay unready; test this block first.
  Fallbacks: ask upstream to expose the feature flag; add private
  endpoints for queue, file, table and web; or relax the baseline for
  this block. The code path was read in `hashicorp/terraform-provider-azurerm`
  at `v4.81.0`; the provider builds from an Upbound fork that was not read.
- O2. Rights of the provider identity (D5). To narrow: a custom role for
  PostgreSQL plus the five narrow built-in roles instead of `Contributor`;
  and a role assignment condition that limits the RBAC role to Network
  Contributor. Both need a change in the lab stack. Or drop the role
  assignment: the platform makes one cluster identity with the subnet role
  and passes its ID as a new platform input, which changes the contract.
- O3. AKS subnet role after creation. Marked `# UNVERIFIED:` in the
  composition. Microsoft documents a user-assigned identity for non-CLI
  clients. Whether a role assignment that follows a system-assigned
  identity is enough with Azure CNI overlay is not tested.
- O4. Data plane access. No block grants a workload or the admin group a
  role on the storage account or the vault. The contract has no input for
  a consumer identity.
- O5. `status.apiServer` reads `status.atProvider.fqdn`. Marked
  `# UNVERIFIED:`. If a private cluster fills only `privateFqdn`, the
  output stays empty.
- O6. SKU and VM size names in the size maps, and their availability in
  `westeurope`. Marked `# UNVERIFIED:`. The PostgreSQL S size is burstable.
- O7. `matchControllerRef` on namespaced managed resources composed by a
  namespaced XR. The field exists; the resolution was not run.
- O8. The AKS private DNS choice (D10) is a reading of the contract, which
  names no zone for the API server.
- O9. PostgreSQL with VNet injection needs a zone name that ends in
  `postgres.database.azure.com`. The placeholder uses the central
  `privatelink.postgres.database.azure.com`. Not checked against Azure.
- O10. `crossplane render` and `beta validate` ran with CLI v2.1.0; the
  download of the v2.4.3 CLI failed. Docker is not usable on this machine,
  so the functions ran as local processes built from the pinned tags, not
  from the published images.
- O11. No kubeconform and no YAML linter ran. Schema validation covers the
  composed resources, the XRs and the provider config, not the
  `Composition`, `Function`, `Provider`, `DeploymentRuntimeConfig` and
  `EnvironmentConfig` objects themselves.
- O12. The Crossplane Helm release is still commented out in the
  controllers layer, on purpose. Until it is enabled, the providers and
  configs layers cannot apply.
- O13. Deleting a vault leaves it soft-deleted with purge protection. A
  new XR with the same namespace and name asks for the same vault name.
  The azurerm default should recover a soft-deleted vault; that is from
  memory and not tested here.

## Prerequisites the platform must provide

Before the first XR, in the lab resource group unless stated otherwise:

1. Enable the Crossplane line in
   `gitops/overlays/common/controllers/kustomization.yaml`.
2. Apply the lab stack with the new `lab.terraform.tfvars`: the binding for
   service account `crossplane-system/provider-azure`, with `Contributor`
   and `Role Based Access Control Administrator`, and the `configs` layer
   path `aks-lab-dev-we-01/configs`.
3. A subnet delegated to `Microsoft.DBforPostgreSQL/flexibleServers`, used
   by nothing else. Placeholder name: `snet-postgres-lab-dev-we-01`.
4. A subnet for private endpoints. Placeholder name:
   `snet-private-endpoints-lab-dev-we-01`.
5. Three private DNS zones, each linked to the VNet of the cluster and of
   every consumer: `privatelink.postgres.database.azure.com`,
   `privatelink.blob.core.windows.net`, `privatelink.vaultcore.azure.net`.
6. An Entra group for administrators: its object ID and display name.
7. Fill `environment-config.yaml` in the cluster overlay: the admin group,
   and the real names of items 3 to 5 if they differ. The resource group,
   node subnet and workspace names follow the lab stack.
8. Room in the node subnet for the nodes of every `KubernetesCluster`
   instance (1 or 3 nodes per instance; pods use the overlay range).
9. Resource providers registered in the subscription:
   `Microsoft.DBforPostgreSQL`, `Microsoft.Storage`, `Microsoft.KeyVault`,
   `Microsoft.ContainerService`, `Microsoft.Network`, `Microsoft.Insights`.
10. If the zones or subnets live outside the lab resource group, as in a
    hub of an Azure Landing Zone: the provider identity needs Network
    Contributor on the two subnets and Private DNS Zone Contributor on the
    zones. The lab stack assigns roles on the lab resource group only.

## Findings for the PoC scorecard

Facts only. Counts come from the files in this repo.

- Blocks: 4 of 4 have an XRD, an Azure composition and an example. None
  ran against Azure.
- Developer inputs: 6 in total (postgresql 3, object-storage 1,
  secret-store 0, kubernetes-cluster 2). Cloud-specific inputs: 0.
  Required inputs: 4.
- The old postgres XRD had 12 inputs; 7 were Azure concepts (resource
  group, three VNet fields, subnet CIDR, two Entra fields).
- Platform inputs: 13 keys in one object per cluster. All 13 are read by
  at least one composition.
- Outputs: 11 status fields, named as in the contract.
- Developer YAML per instance: 8 to 11 lines, comments included.
- Platform YAML per block (XRD plus composition, comments included):
  postgresql 63 + 266, object-storage 55 + 269, secret-store 38 + 228,
  kubernetes-cluster 53 + 280. About 95 lines of each composition are
  the same in all four (pipeline head and patch sets); patch-and-transform
  has no way to share them between compositions.
- Composed Azure resources per instance: postgresql 4, object-storage 4,
  secret-store 3, kubernetes-cluster 3.
- DO4 per block, as configured, not as observed in Azure:
  - tagging: 4 of 4
  - Entra ID with local or key authentication off: 4 of 4
  - diagnostic setting to the workspace: 4 of 4
  - public network access off: 4 of 4
- Components to run: Crossplane core, 7 provider members plus the family
  provider, 2 functions. All pinned: chart 2.4.3, providers v2.8.0,
  functions v0.11.3 and v0.9.3.
- Azure rights of the control plane: `Contributor` and `Role Based Access
  Control Administrator` on one resource group, held by one identity.
- Adding a second cloud touches no existing file of a block: it adds one
  directory per block and one configs directory per cloud.
- Offline checks available without a cluster: kustomize build, `crossplane
  render` and `crossplane beta validate`. Dependent resources (diagnostic
  setting, private endpoint, role assignment) appear one reconcile after
  the resource they point at.
- Open risks that can change the outcome: O1 (storage account may not
  become ready with this baseline) and O2 (control plane rights).
