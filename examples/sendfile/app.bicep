extension radius

// sendfile on a Radius environment.
//
// The app declares what it needs. The building blocks provision Azure
// through the recipes of the environment. The Dapr components turn those
// resources into the sidecar APIs that app.py calls.
//
// Open points, in docs/decisions/radius.md:
// - The connectionString secret pg-credentials must exist in the vault
//   of the secret-store block. Who writes it there is a platform task.
// - The secret-store block does not expose its vault name as a property,
//   so the platform passes it here as a parameter.

@description('The Radius environment to deploy to, as rad sets it.')
param environment string

@description('Image of the sendfile container.')
param image string

@description('Name of the vault behind the secret-store building block.')
param keyVaultName string

@secure()
@description('Value the type requires. The recipes use Entra ID instead.')
param databasePassword string

var databaseName = 'sendfile'
var containerName = 'sendfile'
var appId = 'sendfile'

resource app 'Radius.Core/applications@2025-08-01-preview' = {
  name: 'sendfile'
  properties: {
    environment: environment
  }
}

resource database 'Radius.Data/postgreSqlDatabases@2025-08-01-preview' = {
  name: 'sendfile-db'
  properties: {
    environment: environment
    application: app.id
    size: 'S'
    database: databaseName
    username: 'unused'
    password: databasePassword
  }
}

resource store 'Radius.Storage/objectStorage@2025-08-01-preview' = {
  name: 'sendfile-store'
  properties: {
    environment: environment
    application: app.id
    containerName: containerName
  }
}

resource vault 'Radius.Security/secrets@2025-08-01-preview' = {
  name: 'sendfile-secrets'
  properties: {
    environment: environment
    application: app.id
    data: {}
  }
}

// Dapr components, through the legacy Applications.Dapr types.
//
// The new Radius.Dapr types exist in resource-types-contrib, but the
// edge control plane does not register that namespace yet, and the Bicep
// extension has no types for them (BCP081). The legacy types are still
// registered and the edge Dapr samples use them.
resource daprSecrets 'Applications.Dapr/secretStores@2023-10-01-preview' = {
  name: 'secretstore'
  location: 'global'
  properties: {
    environment: environment
    application: app.id
    resourceProvisioning: 'manual'
    type: 'secretstores.azure.keyvault'
    version: 'v1'
    metadata: {
      vaultName: {
        value: keyVaultName
      }
    }
  }
}

resource daprState 'Applications.Dapr/stateStores@2023-10-01-preview' = {
  name: 'statestore'
  location: 'global'
  properties: {
    environment: environment
    application: app.id
    resourceProvisioning: 'manual'
    type: 'state.postgresql'
    version: 'v2'
    metadata: {
      connectionString: {
        secretKeyRef: {
          name: 'pg-credentials'
          key: 'connectionString'
        }
      }
    }
    auth: {
      secretStore: daprSecrets.properties.componentName
    }
  }
}

resource web 'Radius.Compute/containers@2025-08-01-preview' = {
  name: 'sendfile'
  properties: {
    environment: environment
    application: app.id
    containers: {
      sendfile: {
        image: image
        ports: {
          http: {
            containerPort: 8080
          }
        }
        readinessProbe: {
          httpGet: {
            path: '/healthz'
            port: 8080
          }
        }
      }
    }
    connections: {
      db: {
        source: database.id
      }
      store: {
        source: store.id
      }
      secrets: {
        source: daprSecrets.id
      }
      state: {
        source: daprState.id
      }
    }
    extensions: {
      daprSidecar: {
        appId: appId
        appPort: 8080
      }
    }
  }
}
