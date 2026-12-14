// Kubernetes cluster ${{ values.name }}, requested through Backstage.
// Shape follows radius/types/cluster.bicep. The same file deploys against the
// scenario B and the scenario C environment.
// No application property on purpose: a cluster outlives an application.
extension radius
// The extension of the custom type; radius/types/bicepconfig.json declares it.
extension demoPlatform

@description('The ID of the Radius environment. Set by the rad CLI.')
param environment string

resource cluster 'Demo.Platform/kubernetesClusters@2025-08-01-preview' = {
  name: '${{ values.name }}'
  properties: {
    environment: environment
    size: '${{ values.size }}'
{%- if values.kubernetesVersion %}
    kubernetesVersion: '${{ values.kubernetesVersion }}'
{%- endif %}
  }
}

output apiServer string = cluster.properties.apiServer
output oidcIssuerUrl string = cluster.properties.oidcIssuerUrl
