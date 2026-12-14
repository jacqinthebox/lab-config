// Radius application orders, scaffolded through Backstage.
// The same file serves scenario B and C: the Radius environment decides
// which recipes run. Nothing here names a cloud, a network or a SKU.
// Shape and names follow radius/app/demo.bicep.
extension radius

@description('The ID of the Radius environment. Set by the rad CLI.')
param environment string

// Radius.Data/postgreSqlDatabases requires username and password. The
// platform baseline is Entra ID only, so no recipe in this repo uses them.
@secure()
@description('Required by the resource type. Not sent to the database.')
param databasePassword string

resource app 'Radius.Core/applications@2025-08-01-preview' = {
  name: 'orders'
  properties: {
    environment: environment
  }
}

// Building block: postgresql.
resource database 'Radius.Data/postgreSqlDatabases@2025-08-01-preview' = {
  name: 'orders-db'
  properties: {
    environment: environment
    application: app.id
    size: 'S'
    database: 'orders'
    username: 'unused'
    password: databasePassword
  }
}

// Building block: object-storage.
resource files 'Radius.Storage/objectStorage@2025-08-01-preview' = {
  name: 'orders-files'
  properties: {
    environment: environment
    application: app.id
    containerName: 'orders-files'
  }
}

// Building block: secret-store. The block is a vault, not a set of values.
// The type requires data: keep it empty; the recipes refuse values.
resource secretStore 'Radius.Security/secrets@2025-08-01-preview' = {
  name: 'orders-secrets'
  properties: {
    environment: environment
    application: app.id
    data: {}
  }
}

resource workload 'Radius.Compute/containers@2025-08-01-preview' = {
  name: 'orders'
  properties: {
    environment: environment
    application: app.id
    containers: {
      main: {
        image: 'ghcr.io/example/orders:1.4.2'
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
    // A connection injects CONNECTION_<NAME>_<PROPERTY> variables, such as
    // CONNECTION_DATABASE_HOST and CONNECTION_FILES_ENDPOINT.
    // No connection to secretStore, as in radius/app/demo.bicep: the block
    // has no Kubernetes Secret for the containers recipe to reference.
    connections: {
      database: {
        source: database.id
      }
      files: {
        source: files.id
      }
    }
  }
}
