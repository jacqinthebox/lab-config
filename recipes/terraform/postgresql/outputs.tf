# The recipe result: what Radius returns to the application and tracks.
output "result" {
  value = {
    values = {
      fqdn          = module.server.fqdn
      serverName    = module.server.name
      databaseName  = module.server.database_name
      serverId      = module.server.resource_id
    }
    secrets   = {}
    resources = [module.server.resource_id]
  }
}
