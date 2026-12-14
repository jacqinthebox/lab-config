# Scenario B, kubernetes-cluster block: AKS for the custom type
# Demo.Platform/kubernetesClusters. A custom recipe, because the size mapping
# and the apiServer URL need logic.

locals {
  cluster_name = "aks-${substr(sha256(var.context.resource.id), 0, 8)}"

  # A platform choice, not checked against regional quota or availability.
  sizes = {
    S = { vm_size = "Standard_D2s_v5", node_count = 1 }
    M = { vm_size = "Standard_D4s_v5", node_count = 3 }
    L = { vm_size = "Standard_D8s_v5", node_count = 3 }
  }
  size = local.sizes[var.context.resource.properties.size]

  tags = merge(var.tags, {
    "building-block" = "kubernetes-cluster"
    instance         = var.context.resource.name
  })
}

module "cluster" {
  source  = "Azure/avm-res-containerservice-managedcluster/azurerm"
  version = "0.9.0"

  name       = local.cluster_name
  location   = var.location
  parent_id  = var.context.azure.resourceGroup.id
  dns_prefix = local.cluster_name
  tags       = local.tags

  # Null lets AKS pick its default version.
  kubernetes_version = try(var.context.resource.properties.kubernetesVersion, null)

  sku = {
    name = "Base"
    tier = "Standard"
  }

  default_agent_pool = {
    name           = "system"
    mode           = "System"
    vm_size        = local.size.vm_size
    count_of       = local.size.node_count
    vnet_subnet_id = var.node_subnet_id
  }

  network_profile = {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
  }

  # Entra ID only: Azure RBAC for Kubernetes, no local accounts.
  aad_profile = {
    managed                = true
    enable_azure_rbac      = true
    tenant_id              = var.tenant_id
    admin_group_object_ids = [var.admin_group_object_id]
  }
  disable_local_accounts = true

  # Private API server. Mode "none" creates no private DNS zone, because the
  # contract has no zone for AKS and a block must not create one. AKS then
  # publishes the private address under the public FQDN.
  # UNVERIFIED: that AKS requires the public FQDN when the zone mode is none.
  api_server_access_profile = {
    enable_private_cluster             = true
    enable_private_cluster_public_fqdn = true
    private_dns_zone                   = "none"
  }

  oidc_issuer_profile = {
    enabled = true
  }
  security_profile = {
    workload_identity = {
      enabled = true
    }
  }

  diagnostic_settings = {
    default = {
      workspace_resource_id = var.log_analytics_workspace_id
    }
  }

  # No usage data to Microsoft from a government tenant.
  enable_telemetry = false
}
