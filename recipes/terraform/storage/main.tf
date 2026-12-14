# Scenario B building block: Storage Account recipe (Terraform). Same AVM
# module family as the golden path; interface mirrors the XRD set.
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
  rg = coalesce(var.resource_group_name, try(var.context.azure.resourceGroup.name, null))
  # parent_id for the AVM module: the resource group ARM ID.
  rg_id = coalesce(
    try(var.context.azure.resourceGroup.id, null),
    try("/subscriptions/${var.context.azure.subscription.subscriptionId}/resourceGroups/${local.rg}", null),
  )
  # Storage account names: 3-24 lowercase letters and digits, globally unique.
  account_name = "st${substr(sha256(var.context.resource.id), 0, 12)}"
}

module "storage" {
  source  = "Azure/avm-res-storage-storageaccount/azurerm"
  version = "0.11.0"

  name      = local.account_name
  location  = var.location
  parent_id = local.rg_id
  tags      = { radius-resource = var.context.resource.name }

  account_tier               = var.size == "small" ? "Standard" : "Premium"
  account_kind               = var.size == "small" ? "StorageV2" : "BlockBlobStorage"
  account_replication_type   = var.size == "small" ? "LRS" : "ZRS"
  https_traffic_only_enabled = true
  min_tls_version            = "TLS1_2"
  shared_access_key_enabled  = false
}
