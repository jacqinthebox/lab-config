// Radius application hello, scaffolded through Backstage.
// The same file serves scenario B and C: the Radius environment decides
// which recipes run. Nothing here names a cloud, a network or a SKU.
// Shape and names follow radius/app/demo.bicep.
extension radius

@description('The ID of the Radius environment. Set by the rad CLI.')
param environment string

resource app 'Radius.Core/applications@2025-08-01-preview' = {
  name: 'hello'
  properties: {
    environment: environment
  }
}

resource workload 'Radius.Compute/containers@2025-08-01-preview' = {
  name: 'hello'
  properties: {
    environment: environment
    application: app.id
    containers: {
      main: {
        image: 'ghcr.io/example/hello:0.1.0'
        ports: {
          http: {
            containerPort: 8080
          }
        }
        // Starting values; change them in the pull request when the
        // workload needs more. Add probes there too: the path depends on
        // the workload.
        resources: {
          requests: {
            cpu: '0.1'
            memoryInMib: 128
          }
          limits: {
            cpu: '0.5'
            memoryInMib: 256
          }
        }
      }
    }
  }
}
