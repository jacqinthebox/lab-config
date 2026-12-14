// Scenario B, "existing module as recipe": the Recipe Pack points the Radius
// resource types straight at Azure Verified Modules. No wrapper module, no
// context/result plumbing; Radius maps parameters and outputs.
//
// Networking prerequisite: PostgreSQL Flexible Server needs a dedicated,
// delegated subnet. The developer (or the environment) provides the subnet ID
// as the subnetId property; the AVM module does not create subnets.
extension radius

resource pack 'Radius.Core/recipePacks@2025-08-01-preview' = {
  name: 'azure-lab'
  properties: {
    recipes: {
      'Radius.Data/postgreSqlDatabases': {
        kind: 'terraform'
        source: 'Azure/avm-res-dbforpostgresql-flexibleserver/azurerm:0.3.0'
        parameters: {
          name: 'psql-{{context.resource.name}}'
          location: 'westeurope'
          resource_group_name: '{{context.azure.resourceGroup.name}}'
          sku_name: '{{context.resource.properties.size == "small" ? "B_Standard_B1ms" : "GP_Standard_D2ds_v4"}}'
          server_version: '17'
          storage_mb: '{{context.resource.properties.size == "small" ? "32768" : "131072"}}'
          backup_retention_days: 10
          zone: '1'
          public_network_access_enabled: false
          delegated_subnet_id: '{{context.resource.properties.subnetId}}'
          authentication: {
            active_directory_auth_enabled: true
            password_auth_enabled: false
          }
          ad_administrator: {
            default: {
              tenant_id: '<tenant-id>'
              object_id: '{{context.resource.properties.adminGroupObjectId}}'
              principal_name: '{{context.resource.properties.adminGroupPrincipalName}}'
              principal_type: 'Group'
            }
          }
        }
        outputs: {
          host: 'fqdn'
          database: 'database_name'
          serverId: 'resource_id'
        }
      }
      'Radius.Storage/objectStorage': {
        kind: 'terraform'
        source: 'Azure/avm-res-storage-storageaccount/azurerm:0.11.0'
        parameters: {
          name: 'st{{context.resource.name}}'
          location: 'westeurope'
          parent_id: '{{context.azure.resourceGroup.id}}'
          account_tier: 'Standard'
          account_kind: 'StorageV2'
          account_replication_type: 'LRS'
          https_traffic_only_enabled: true
          min_tls_version: 'TLS1_2'
          shared_access_key_enabled: false
        }
        outputs: {
          endpoint: 'fqdn'
        }
      }
    }
  }
}
