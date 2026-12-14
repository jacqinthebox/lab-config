output "result" {
  value = {
    values = {
      apiServer     = data.kubernetes_resource.this.object.status.apiServer
      oidcIssuerUrl = data.kubernetes_resource.this.object.status.oidcIssuerUrl
    }
    resources = [
      "/planes/kubernetes/local/namespaces/${local.namespace}/providers/demo.platform/KubernetesCluster/${local.xr_name}"
    ]
  }
}
