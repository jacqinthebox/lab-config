subscription_id = "d0a6cfa4-2b0a-4f32-b22c-ef0407dab99c"
tenant_id       = "223fd86e-568e-4cf6-aff2-fd713a32ff1d"
workload        = "lab"
environment     = "dev"
# Entra group object IDs that get cluster admin. Empty: only the deployer.
admin_group_object_ids = ["6a1a348e-6256-40d2-8456-46194d9e698f"]
tags                   = { purpose = "lab" }

allowed_ip_ranges = ["81.207.207.150/32"]

# Application VNets, empty, peered with the lab VNet (10.100.0.0/16).
workload_vnets = {
  app = "10.101.0.0/16"
}

gitops = {
  repository_url = "https://github.com/jacqinthebox/lab-config.git"
  path           = "./gitops/overlays"
  layers = [
    { name = "controllers", path = "common/controllers", timeout = 600 },
    { name = "providers", path = "common/providers/azure", depends_on = ["controllers"], timeout = 600 },
    { name = "configs", path = "common/configs/azure", depends_on = ["providers"] },
    { name = "apps", path = "aks-lab-dev-we-01/apps", depends_on = ["configs"] },
  ]
}

workload_identity_bindings = {
  crossplane = {
    namespace            = "crossplane-system"
    service_account      = "provider-azure"
    flux_substitution    = "CROSSPLANE_CLIENT_ID"
    resource_group_roles = ["Storage Account Contributor"]
  }
}
