# Scenario C, kubernetes-cluster block: create a KubernetesCluster XR for the
# custom type Demo.Platform/kubernetesClusters and wait for Crossplane.

locals {
  namespace = var.context.runtime.kubernetes.namespace

  # Valid Kubernetes name, and unique when two applications in the same
  # namespace use the same resource name.
  xr_name = lower("${var.context.resource.name}-${substr(sha256(var.context.resource.id), 0, 8)}")

  kubernetes_version = try(var.context.resource.properties.kubernetesVersion, null)
}

resource "kubernetes_manifest" "this" {
  manifest = {
    apiVersion = "demo.platform/v1alpha1"
    kind       = "KubernetesCluster"
    metadata = {
      name      = local.xr_name
      namespace = local.namespace
      labels = {
        "demo.platform/building-block" = "kubernetes-cluster"
        "demo.platform/instance"       = var.context.resource.name
      }
    }
    spec = merge(
      { size = var.context.resource.properties.size },
      # Leave the field out when the developer did not set a version.
      local.kubernetes_version == null ? {} : { kubernetesVersion = local.kubernetes_version },
    )
  }

  # Crossplane sets Ready when every composed resource is ready.
  wait {
    condition {
      type   = "Ready"
      status = "True"
    }
  }

  timeouts {
    create = var.ready_timeout
    update = var.ready_timeout
    delete = var.ready_timeout
  }
}

# Read the status in a separate step, after the wait, so the outputs never
# come from an object that was read before Crossplane filled the status.
data "kubernetes_resource" "this" {
  api_version = "demo.platform/v1alpha1"
  kind        = "KubernetesCluster"

  metadata {
    name      = local.xr_name
    namespace = local.namespace
  }

  depends_on = [kubernetes_manifest.this]
}
