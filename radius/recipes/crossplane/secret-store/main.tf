# Scenario C, secret-store block: create a SecretStore XR and wait for
# Crossplane. One XR, so one vault, for each Radius.Security/secrets resource.

# The block provisions the vault only, and the XR has no field for values.
# Fail loudly: a developer who passes values must not think they are stored.
resource "terraform_data" "no_secret_values" {
  lifecycle {
    precondition {
      condition     = length(try(var.context.resource.properties.data, {})) == 0
      error_message = "The secret-store block creates a vault and stores no values. Set data to {} and write secrets with the workload identity."
    }
  }
}

locals {
  namespace = var.context.runtime.kubernetes.namespace

  # Valid Kubernetes name, and unique when two applications in the same
  # namespace use the same resource name.
  xr_name = lower("${var.context.resource.name}-${substr(sha256(var.context.resource.id), 0, 8)}")
}

resource "kubernetes_manifest" "this" {
  manifest = {
    apiVersion = "demo.platform/v1alpha1"
    kind       = "SecretStore"
    metadata = {
      name      = local.xr_name
      namespace = local.namespace
      labels = {
        "demo.platform/building-block" = "secret-store"
        "demo.platform/instance"       = var.context.resource.name
      }
    }
    spec = {}
  }

  # Crossplane sets Ready when every composed resource is ready.
  wait {
    condition {
      type   = "Ready"
      status = "True"
    }
  }

  depends_on = [terraform_data.no_secret_values]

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
  kind        = "SecretStore"

  metadata {
    name      = local.xr_name
    namespace = local.namespace
  }

  depends_on = [kubernetes_manifest.this]
}
