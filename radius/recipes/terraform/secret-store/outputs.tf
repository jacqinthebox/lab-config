# Radius.Security/secrets declares no vaultUri or name property, so Radius
# keeps these values in status.computedValues only. See docs/decisions/radius.md.
output "result" {
  value = {
    values = {
      vaultUri = module.vault.uri
      name     = module.vault.name
    }
    resources = [module.vault.resource_id]
  }
}
