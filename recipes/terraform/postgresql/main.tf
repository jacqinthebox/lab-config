# Scenario B building block: PostgreSQL Flexible Server recipe (Terraform).
# Same AVM module and baseline as the cnc golden path; the interface mirrors
# the XPostgresFlexibleServer XRD so A and B can be compared on equal terms.
terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "4.81.0"
    }
  }
}

locals {
  # Radius provides the resource group through the environment's Azure scope;
  # the parameter overrides it when set.
  rg = coalesce(var.resource_group_name, try(var.context.azure.resourceGroup.name, null))
  # Stable name: same Radius resource always targets the same server.
  server_name = "psql-${substr(sha256(var.context.resource.id), 0, 8)}"
}

# Azure requires a subnet dedicated to Microsoft.DBforPostgreSQL/flexibleServers.
resource "azurerm_subnet" "this" {
  name                 = "${local.server_name}-subnet"
  resource_group_name  = var.vnet_resource_group_name
  virtual_network_name = var.vnet_name
  address_prefixes     = [var.subnet_cidr]

  delegation {
    name = "pg"
    service_delegation {
      name    = "Microsoft.DBforPostgreSQL/flexibleServers"
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }
}

resource "azurerm_private_dns_zone" "this" {
  name                = "privatelink.postgres.database.azure.com"
  resource_group_name = local.rg
}

resource "azurerm_private_dns_zone_virtual_network_link" "this" {
  name                  = "${local.server_name}-link"
  resource_group_name   = local.rg
  private_dns_zone_name = azurerm_private_dns_zone.this.name
  virtual_network_id    = var.vnet_id
}

module "server" {
  source  = "Azure/avm-res-dbforpostgresql-flexibleserver/azurerm"
  version = "0.3.0"

  name                = local.server_name
  resource_group_name = local.rg
  location            = var.location

  sku_name              = var.size == "small" ? "B_Standard_B1ms" : (var.size == "medium" ? "GP_Standard_D2ds_v4" : "GP_Standard_D4ds_v4")
  server_version        = "17"
  storage_mb            = var.size == "small" ? 32768 : (var.size == "medium" ? 131072 : 262144)
  storage_tier          = var.size == "small" ? "P4" : (var.size == "medium" ? "P20" : "P30")
  backup_retention_days = var.backup_retention_days
  zone                  = var.zone
  auto_grow_enabled     = true

  authentication = {
    active_directory_auth_enabled = true
    password_auth_enabled         = false
  }
  ad_administrator = {
    "default" = {
      tenant_id      = var.tenant_id
      object_id      = var.admin_group_object_id
      principal_name = var.admin_group_principal_name
      principal_type = "Group"
    }
  }

  public_network_access_enabled = false
  private_endpoints             = {}
  delegated_subnet_id           = azurerm_subnet.this.id
  private_dns_zone_id           = azurerm_private_dns_zone.this.id

  diagnostic_settings = var.log_analytics_workspace_id == null ? {} : {
    default = {
      name                  = "diag-${local.server_name}"
      workspace_resource_id = var.log_analytics_workspace_id
    }
  }
}
