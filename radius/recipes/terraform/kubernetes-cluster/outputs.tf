output "result" {
  value = {
    values = {
      apiServer     = "https://${module.cluster.fqdn}"
      oidcIssuerUrl = module.cluster.oidc_issuer_profile_issuer_url
    }
    resources = [module.cluster.resource_id]
  }
}
