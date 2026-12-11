# Lab instance for lab-azurerm-platform-stack. No secrets in this file.
# Fill in your own IDs: az account show --query "{sub:id, tenant:tenantId}"
subscription_id        = "00000000-0000-0000-0000-000000000000"
tenant_id              = "00000000-0000-0000-0000-000000000000"
workload               = "lab"
environment            = "dev"
# Entra group object IDs that get cluster admin. Empty: only the deployer.
admin_group_object_ids = []
tags                   = { purpose = "lab" }

# Your public IP: curl -s https://ifconfig.me
allowed_ip_ranges = ["<your-ip>/32"]

# Public repo, so Flux needs no secret. For a private repo, set secret_name
# and create that cluster secret after the apply.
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
    service_account      = "provider-azure-storage"
    flux_substitution    = "CROSSPLANE_CLIENT_ID"
    resource_group_roles = ["Storage Account Contributor"]
  }
}
