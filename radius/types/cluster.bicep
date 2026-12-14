// The kubernetes-cluster building block through the custom type
// Demo.Platform/kubernetesClusters. The same file deploys against the
// scenario B and the scenario C environment.
//
// Not part of app/demo.bicep on purpose: a cluster outlives an application,
// so it has no application property and belongs to the environment.
extension radius
extension demoPlatform

@description('The ID of the Radius environment. Set by the rad CLI.')
param environment string

resource cluster 'Demo.Platform/kubernetesClusters@2025-08-01-preview' = {
  name: 'demo-cluster'
  properties: {
    environment: environment
    size: 'S'
  }
}

output apiServer string = cluster.properties.apiServer
output oidcIssuerUrl string = cluster.properties.oidcIssuerUrl
