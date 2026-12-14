// One application for scenario B and scenario C. It names building blocks
// through Radius resource types only; the environment decides how they are
// provisioned (Terraform recipes in B, Crossplane XRs in C).
//
// Shape follows radius-project/samples branch edge at commit 1ebbe80
// (samples/sosedoff-pgweb and samples/drakkan-sftpgo). Decisions: docs/decisions/radius.md.
extension radius

@description('The ID of the Radius environment. Set by the rad CLI.')
param environment string

// Radius.Data/postgreSqlDatabases requires username and password. The
// platform baseline is Entra ID only, so no recipe in this repo uses them.
@secure()
@description('Required by the resource type. Not sent to the database.')
param databasePassword string

resource app 'Radius.Core/applications@2025-08-01-preview' = {
  name: 'demo'
  properties: {
    environment: environment
  }
}

// Building block: postgresql.
resource database 'Radius.Data/postgreSqlDatabases@2025-08-01-preview' = {
  name: 'demo-db'
  properties: {
    environment: environment
    application: app.id
    size: 'S'
    database: 'demo'
    username: 'unused'
    password: databasePassword
  }
}

// Building block: object-storage.
resource files 'Radius.Storage/objectStorage@2025-08-01-preview' = {
  name: 'demo-files'
  properties: {
    environment: environment
    application: app.id
    containerName: 'uploads'
  }
}

// Building block: secret-store. The block is a Key Vault, not a set of
// values, and the type requires data: keep it empty. The recipes refuse
// values so that no secret is dropped without an error.
resource secretStore 'Radius.Security/secrets@2025-08-01-preview' = {
  name: 'demo-secrets'
  properties: {
    environment: environment
    application: app.id
    data: {}
  }
}

resource web 'Radius.Compute/containers@2025-08-01-preview' = {
  name: 'demo-web'
  properties: {
    environment: environment
    application: app.id
    containers: {
      web: {
        // Upstream publishes no version tag for this image: pin the digest
        // that the tag latest pointed to on 2026-12-14.
        image: 'ghcr.io/radius-project/samples/demo@sha256:42e8de3b8b36605f114577b69a09d2ca8fd787703856fcd17148bba7a3ae8b15'
        ports: {
          web: {
            containerPort: 3000
          }
        }
        readinessProbe: {
          httpGet: {
            path: '/healthz'
            port: 3000
          }
        }
      }
    }
    // A connection injects CONNECTION_<NAME>_<PROPERTY> variables, such as
    // CONNECTION_DATABASE_HOST and CONNECTION_FILES_ENDPOINT.
    // No connection to secretStore: the containers recipe turns that into
    // Kubernetes Secret references, and the block has no Kubernetes Secret.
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
