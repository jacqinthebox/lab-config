# Radius.Security/secrets declares no vaultUri or name property, so Radius
# keeps these values in status.computedValues only. See docs/decisions/radius.md.
output "result" {
  value = {
    values = {
      vaultUri = data.kubernetes_resource.this.object.status.vaultUri
      name     = data.kubernetes_resource.this.object.status.name
    }
    resources = [
      "/planes/kubernetes/local/namespaces/${local.namespace}/providers/demo.platform/SecretStore/${local.xr_name}"
    ]
  }
}
