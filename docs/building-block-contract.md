# Building block contract

This is the shared interface for the PoC.
Scenario A, B and C must offer the same building blocks with the same
developer inputs and the same outputs.
Only then can the scorecard compare the scenarios fairly.

Source: `docs/poc-architecture-intake.md`.

## Rules

- Developer inputs are cloud-neutral. No resource group, no VNet, no subnet,
  no Entra object ID and no SKU name in a developer input (DO3).
- Platform inputs come from the platform team, once per environment.
  They never come from the developer.
- Every block gets tagging, RBAC, logging and network security by default,
  without extra developer input (DO4).
- Names and sizes match the Radius built-in types where one exists, so the
  three scenarios use the same words.

## Building blocks

| Block | Azure service | Crossplane kind | Radius type |
| --- | --- | --- | --- |
| postgresql | PostgreSQL Flexible Server | `PostgreSqlDatabase` | `Radius.Data/postgreSqlDatabases` |
| object-storage | Storage Account + container | `ObjectStorage` | `Radius.Storage/objectStorage` |
| secret-store | Key Vault | `SecretStore` | `Radius.Security/secrets` |
| kubernetes-cluster | AKS | `KubernetesCluster` | custom type |

Crossplane API group: `demo.platform`, version `v1alpha1`, namespaced XRs.

## Developer inputs and outputs

### postgresql

- Inputs: `size` (`S`, `M` or `L`, required), `database` (required),
  `backupRetentionDays` (default 10).
- Outputs: `host`, `port`, `database`.

### object-storage

- Inputs: `containerName` (required).
- Outputs: `endpoint`, `accountName`, `containerName`, `protocol`.

### secret-store

- Inputs: none required.
- Outputs: `vaultUri`, `name`.

### kubernetes-cluster

- Inputs: `size` (`S`, `M` or `L`, required), `kubernetesVersion` (optional).
- Outputs: `apiServer`, `oidcIssuerUrl`.

## Platform inputs (once per environment)

Scenario A reads them from a Crossplane `EnvironmentConfig`.
Scenario B and C read them from the Radius environment (`recipeParameters`
and the Azure provider scope).

- `location` and `resourceGroupName`
- `tenantId`
- `tags`
- `logAnalyticsWorkspaceId`
- `adminGroup.objectId` and `adminGroup.principalName`
- `network.postgresSubnetId`: one subnet, delegated to PostgreSQL
- `network.postgresPrivateDnsZoneId`
- `network.privateEndpointSubnetId`
- `network.blobPrivateDnsZoneId` and `network.vaultPrivateDnsZoneId`
- `network.nodeSubnetId`: for the kubernetes-cluster block

The platform owns these network resources, in line with Azure Landing Zones.
A building block does not create subnets or private DNS zones.

## Baseline per block (DO4)

- Tagging: the platform tags plus `building-block` and `instance`.
- RBAC: Entra ID authentication; local or key-based authentication off
  where the service allows it.
- Logging: a diagnostic setting to the Log Analytics workspace.
- Network: public network access off; private access through the platform
  subnets and private DNS zones.
