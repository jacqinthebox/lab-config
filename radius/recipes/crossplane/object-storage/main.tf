# Scenario C, object-storage block: create an ObjectStorage XR and wait for
# Crossplane.

locals {
  namespace = var.context.runtime.kubernetes.namespace

  # Valid Kubernetes name, and unique when two applications in the same
  # namespace use the same resource name.
  xr_name = lower("${var.context.resource.name}-${substr(sha256(var.context.resource.id), 0, 8)}")
}

resource "kubernetes_manifest" "this" {
  manifest = {
    apiVersion = "demo.platform/v1alpha1"
    kind       = "ObjectStorage"
    metadata = {
      name      = local.xr_name
      namespace = local.namespace
      labels = {
        "demo.platform/building-block" = "object-storage"
        "demo.platform/instance"       = var.context.resource.name
      }
    }
    spec = {
      # The fallback equals the schema default of the Radius type.
      containerName = try(var.context.resource.properties.containerName, "data")
    }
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
  kind        = "ObjectStorage"

  metadata {
    name      = local.xr_name
    namespace = local.namespace
  }

  depends_on = [kubernetes_manifest.this]
}
