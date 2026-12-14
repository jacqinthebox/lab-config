# Radius copies a value onto the resource only when the resource type declares
# a property with that name. Radius.Storage/objectStorage as pinned by Radius
# edge (Radius.Storage/v0.3.0) declares all four.
output "result" {
  value = {
    values = {
      endpoint      = "https://${module.storage.fqdn["blob"]}/"
      accountName   = module.storage.name
      containerName = local.container_name
      protocol      = "azureBlob"
    }
    resources = [module.storage.resource_id]
  }
}
