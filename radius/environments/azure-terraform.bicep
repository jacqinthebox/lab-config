// Scenario B: Backstage -> Radius -> Azure.
// A recipe pack and an environment. Recipes provision Azure through Terraform
// and Azure Verified Modules (AVM).
//
// Shape follows radius-project/samples branch edge at commit 1ebbe80,
// samples/*/env-azure.bicep.
// Decisions and evidence: docs/decisions/radius.md.
extension radius

@description('Azure subscription the environment provisions into.')
param azureSubscriptionId string

@description('Azure resource group the environment provisions into. Must exist.')
param azureResourceGroup string

@description('Client ID of the workload identity that Radius uses for Azure, as given to rad credential register azure wi. Not a secret.')
param radiusAzureClientId string

@description('Repository that holds the recipes, as host/org/repo. The repository is private: see the prerequisites in radius/README.md.')
param recipesRepo string = 'github.com/jacqinthebox/lab-config'

@description('Git tag or commit SHA of the recipes. No default: a recipe source must be immutable, so never pass a branch name.')
param recipesRef string

@description('Kubernetes namespace of the environment. Must exist.')
param kubernetesNamespace string = 'scenario-b'

// Platform inputs, see docs/building-block-contract.md. They reach the
// recipes through recipeParameters on the environment, never through the
// application.
param location string
param tenantId string
param tags object
param logAnalyticsWorkspaceId string
param adminGroupObjectId string
param adminGroupPrincipalName string
param postgresSubnetId string
param postgresPrivateDnsZoneId string
param privateEndpointSubnetId string
param blobPrivateDnsZoneId string
param vaultPrivateDnsZoneId string
param nodeSubnetId string

@description('Platform default. Radius.Data/postgreSqlDatabases has no such property, so the developer cannot set it.')
param backupRetentionDays int = 10

@description('Set to false only in a lab, so a deleted Key Vault does not block a redeploy.')
param isPurgeProtectionEnabled bool = true

var customRecipes = 'git::https://${recipesRepo}.git//radius/recipes/terraform'

// Platform inputs that every custom recipe takes.
var commonParameters = {
  location: location
  tags: tags
  log_analytics_workspace_id: logAnalyticsWorkspaceId
}

resource pack 'Radius.Core/recipePacks@2025-08-01-preview' = {
  name: 'azure-terraform'
  properties: {
    recipes: {
      // Existing module as recipe: the AVM module alone is enough. Parameter
      // names are the module variables at tag v0.3.0. The values here are the
      // baseline and the mapping of developer inputs; platform inputs come
      // from recipeParameters on the environment.
      'Radius.Data/postgreSqlDatabases': {
        kind: 'terraform'
        source: 'Azure/avm-res-dbforpostgresql-flexibleserver/azurerm:0.3.0'
        parameters: {
          // CAF abbreviation plus a stable hash: unique and repeatable.
          name: 'psql-{{context.azure.resourceNameHash}}'
          resource_group_name: '{{context.azure.resourceGroup.name}}'
          sku_name: '{{context.resource.properties.size == "S" ? "B_Standard_B1ms" : context.resource.properties.size == "M" ? "GP_Standard_D2ds_v4" : "GP_Standard_D4ds_v4"}}'
          storage_mb: '{{context.resource.properties.size == "S" ? 32768 : context.resource.properties.size == "M" ? 131072 : 262144}}'
          server_version: '17'
          // The module default is ZoneRedundant, which a burstable SKU (size
          // S) does not support.
          // UNVERIFIED: that a null value reaches the module through Radius.
          high_availability: null
          databases: {
            default: {
              name: '{{context.resource.properties.database}}'
            }
          }
          public_network_access_enabled: false
          // No usage data to Microsoft from a government tenant.
          enable_telemetry: false
        }
        outputs: {
          // port and database stay as the type sets them (5432 and the
          // developer input); the module has no matching string outputs.
          host: 'fqdn'
        }
      }

      // Custom recipes: the module alone is not enough, see the main.tf of
      // each recipe for the reason.
      'Radius.Storage/objectStorage': {
        kind: 'terraform'
        source: '${customRecipes}/object-storage?ref=${recipesRef}'
      }
      'Radius.Security/secrets': {
        kind: 'terraform'
        source: '${customRecipes}/secret-store?ref=${recipesRef}'
      }
      'Demo.Platform/kubernetesClusters': {
        kind: 'terraform'
        source: '${customRecipes}/kubernetes-cluster?ref=${recipesRef}'
      }

      // Same recipe as the samples, but pinned; the samples use latest. The
      // tag is the resource-types-contrib commit that Radius edge pins for
      // Radius.Compute in deploy/manifest/defaults.yaml. Radius resolves
      // tag@digest by the digest, so the content cannot move. On 2026-12-14
      // the tags edge and latest pointed to the same digest.
      'Radius.Compute/containers': {
        kind: 'bicep'
        source: 'ghcr.io/radius-project/kube-recipes/containers:581148d94d2fc6a29371db487b52cf69ee6305ae@sha256:371fd884c10131e28b595d76b4109022d8357969ffd846740c9b21a9487e80ec'
      }
    }
  }
}

// Radius configures the azurerm, aws and kubernetes providers only. The AVM
// modules also use azapi, which then reads its settings from the process
// environment. These variables repeat, without a secret, what Radius sets
// for azurerm with a workload identity credential
// (pkg/recipes/terraform/config/providers/azure.go, Radius commit f30f4c8c1).
// UNVERIFIED: that azapi authenticates this way inside a Radius recipe.
resource terraformSettings 'Radius.Core/terraformSettings@2025-08-01-preview' = {
  name: 'azure-terraform'
  properties: {
    env: {
      ARM_USE_OIDC: 'true'
      ARM_USE_CLI: 'false'
      ARM_CLIENT_ID: radiusAzureClientId
      ARM_TENANT_ID: tenantId
      ARM_SUBSCRIPTION_ID: azureSubscriptionId
      ARM_OIDC_TOKEN_FILE_PATH: '/var/run/secrets/azure/tokens/azure-identity-token'
    }
  }
}

resource env 'Radius.Core/environments@2025-08-01-preview' = {
  name: 'azure-terraform'
  properties: {
    providers: {
      azure: {
        subscriptionId: azureSubscriptionId
        resourceGroupName: azureResourceGroup
      }
      kubernetes: {
        namespace: kubernetesNamespace
      }
    }
    recipePacks: [
      pack.id
    ]
    terraformSettings: terraformSettings.id
    recipeParameters: {
      // Environment values replace pack values with the same key as a whole
      // (no deep merge), so each key lives in one place only.
      'Radius.Data/postgreSqlDatabases': {
        location: location
        tags: union(tags, {
          'building-block': 'postgresql'
          instance: '{{context.resource.name}}'
        })
        backup_retention_days: backupRetentionDays
        delegated_subnet_id: postgresSubnetId
        private_dns_zone_id: postgresPrivateDnsZoneId
        // Entra ID only. The username and password of the resource type are
        // not mapped to the module.
        authentication: {
          active_directory_auth_enabled: true
          password_auth_enabled: false
          tenant_id: tenantId
        }
        ad_administrator: {
          admin_group: {
            tenant_id: tenantId
            object_id: adminGroupObjectId
            principal_name: adminGroupPrincipalName
            principal_type: 'Group'
          }
        }
        diagnostic_settings: {
          default: {
            workspace_resource_id: logAnalyticsWorkspaceId
          }
        }
      }
      'Radius.Storage/objectStorage': union(commonParameters, {
        private_endpoint_subnet_id: privateEndpointSubnetId
        blob_private_dns_zone_id: blobPrivateDnsZoneId
      })
      'Radius.Security/secrets': union(commonParameters, {
        tenant_id: tenantId
        admin_group_object_id: adminGroupObjectId
        private_endpoint_subnet_id: privateEndpointSubnetId
        vault_private_dns_zone_id: vaultPrivateDnsZoneId
        is_purge_protection_enabled: isPurgeProtectionEnabled
      })
      'Demo.Platform/kubernetesClusters': union(commonParameters, {
        tenant_id: tenantId
        admin_group_object_id: adminGroupObjectId
        node_subnet_id: nodeSubnetId
      })
    }
  }
}
