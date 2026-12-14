# Radius copies a value onto the resource only when the resource type declares
# a property with that name. Radius.Storage/objectStorage as pinned by Radius
# edge (Radius.Storage/v0.3.0) declares all four.
output "result" {
  value = {
    values = {
      endpoint      = data.kubernetes_resource.this.object.status.endpoint
      accountName   = data.kubernetes_resource.this.object.status.accountName
      containerName = data.kubernetes_resource.this.object.status.containerName
      protocol      = data.kubernetes_resource.this.object.status.protocol
    }
    resources = [
      "/planes/kubernetes/local/namespaces/${local.namespace}/providers/demo.platform/ObjectStorage/${local.xr_name}"
    ]
  }
}
