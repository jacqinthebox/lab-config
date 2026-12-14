# Scenario B, object-storage block: Storage Account plus one blob container.
# A custom recipe, because the module alone is not enough: the blob endpoint
# and the protocol value need logic that a recipe pack mapping cannot express.

locals {
  # 3 to 24 lowercase letters and digits, globally unique, and stable for the
  # same Radius resource so a second run targets the same account.
  account_name = "st${substr(sha256(var.context.resource.id), 0, 16)}"

  # The type's schema default is "data". The fallback covers a control plane
  # that does not write schema defaults into the resource.
  container_name = try(var.context.resource.properties.containerName, "data")

  tags = merge(var.tags, {
    "building-block" = "object-storage"
    instance         = var.context.resource.name
  })
}

module "storage" {
  source  = "Azure/avm-res-storage-storageaccount/azurerm"
  version = "0.11.0"

  name      = local.account_name
  location  = var.location
  parent_id = var.context.azure.resourceGroup.id
  tags      = local.tags

  account_kind             = "StorageV2"
  account_tier             = "Standard"
  account_replication_type = "ZRS"

  https_traffic_only_enabled      = true
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false

  # Entra ID only: no account keys, so the recipe returns no secrets.
  shared_access_key_enabled       = false
  default_to_oauth_authentication = true

  public_network_access_enabled = false

  containers = {
    this = {
      name = local.container_name
    }
  }

  private_endpoints = {
    blob = {
      subnet_resource_id            = var.private_endpoint_subnet_id
      subresource_name              = "blob"
      private_dns_zone_resource_ids = [var.blob_private_dns_zone_id]
      tags                          = local.tags
    }
  }

  diagnostic_settings_blob = {
    default = {
      workspace_resource_id = var.log_analytics_workspace_id
      logs                  = [{ category_group = "allLogs" }]
      metrics               = [{ category = "AllMetrics" }]
    }
  }

  # No usage data to Microsoft from a government tenant.
  enable_telemetry = false
}
