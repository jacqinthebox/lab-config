output "result" {
  value = {
    values = {
      host     = data.kubernetes_resource.this.object.status.host
      port     = data.kubernetes_resource.this.object.status.port
      database = data.kubernetes_resource.this.object.status.database
    }
    resources = [
      "/planes/kubernetes/local/namespaces/${local.namespace}/providers/demo.platform/PostgreSqlDatabase/${local.xr_name}"
    ]
  }
}
