// Scenario B: a Radius application that models both the container and the
// infrastructure, deployed against the azure-lab recipe pack (Terraform).
// Scenario C (Radius on top of Crossplane) is not built yet.
//
// Written against the Radius 0.62 resource types (Radius.Core, Radius.Compute,
// Radius.Data). Verify the exact API versions with `rad resource-type show`
// before deploying; preview API versions change between releases.
extension radius

param environment string
param application string

param adminGroupObjectId string
param adminGroupPrincipalName string
param subnetId string

param size string = 'small'

resource db 'Radius.Data/postgreSqlDatabases@2025-08-01-preview' = {
  name: 'demo-db'
  properties: {
    environment: environment
    application: application
    // Developer inputs that the recipe pack maps onto the AVM module.
    size: size
    adminGroupObjectId: adminGroupObjectId
    adminGroupPrincipalName: adminGroupPrincipalName
    subnetId: subnetId
  }
}

resource web 'Radius.Compute/containers@2025-08-01-preview' = {
  name: 'demo'
  properties: {
    application: application
    container: {
      image: 'ghcr.io/radius-project/samples/demo:latest'
      ports: {
        web: {
          containerPort: 3000
        }
      }
      livenessProbe: {
        kind: 'httpGet'
        containerPort: 3000
        path: '/healthz'
        initialDelaySeconds: 10
      }
    }
    connections: {
      db: {
        source: db.id
      }
    }
  }
}
