# Scenario B, secret-store block: one Key Vault for each Radius.Security/secrets
# resource. A custom recipe, because the block is a vault and the type models
# secret values: the recipe must refuse values instead of dropping them.

locals {
  # 3 to 24 characters, globally unique, stable for the same Radius resource.
  vault_name = "kv-${substr(sha256(var.context.resource.id), 0, 16)}"

  tags = merge(var.tags, {
    "building-block" = "secret-store"
    instance         = var.context.resource.name
  })
}

# The block provisions the vault only. Writing values would need a data-plane
# role and a private network path for the Radius identity to every vault.
# Fail loudly: a developer who passes values must not think they are stored.
resource "terraform_data" "no_secret_values" {
  lifecycle {
    precondition {
      condition     = length(try(var.context.resource.properties.data, {})) == 0
      error_message = "The secret-store block creates a Key Vault and stores no values. Set data to {} and write secrets with the workload identity."
    }
  }
}

module "vault" {
  source  = "Azure/avm-res-keyvault-vault/azurerm"
  version = "0.13.2"

  name      = local.vault_name
  location  = var.location
  parent_id = var.context.azure.resourceGroup.id
  tenant_id = var.tenant_id
  tags      = local.tags

  # Entra ID only: Azure RBAC instead of vault access policies.
  legacy_access_policies_enabled = false

  role_assignments = {
    admin_group = {
      role_definition_id_or_name = "Key Vault Administrator"
      principal_id               = var.admin_group_object_id
      principal_type             = "Group"
    }
  }

  public_network_access_enabled = false
  purge_protection_enabled      = var.is_purge_protection_enabled

  private_endpoints = {
    vault = {
      subnet_resource_id            = var.private_endpoint_subnet_id
      subresource_name              = "vault"
      private_dns_zone_resource_ids = [var.vault_private_dns_zone_id]
      tags                          = local.tags
    }
  }

  diagnostic_settings = {
    default = {
      workspace_resource_id = var.log_analytics_workspace_id
    }
  }

  # No usage data to Microsoft from a government tenant.
  enable_telemetry = false

  depends_on = [terraform_data.no_secret_values]
}
