// Radius application ${{ values.name }}, scaffolded through Backstage.
// The same file serves scenario B and C: the Radius environment decides
// which recipes run. Nothing here names a cloud, a network or a SKU.
// Shape and names follow radius/app/demo.bicep.
extension radius

@description('The ID of the Radius environment. Set by the rad CLI.')
param environment string
{%- if values.postgresql %}

// Radius.Data/postgreSqlDatabases requires username and password. The
// platform baseline is Entra ID only, so no recipe in this repo uses them.
@secure()
@description('Required by the resource type. Not sent to the database.')
param databasePassword string
{%- endif %}

resource app 'Radius.Core/applications@2025-08-01-preview' = {
  name: '${{ values.name }}'
  properties: {
    environment: environment
  }
}
{%- if values.postgresql %}

// Building block: postgresql.
resource database 'Radius.Data/postgreSqlDatabases@2025-08-01-preview' = {
  name: '${{ values.name }}-db'
  properties: {
    environment: environment
    application: app.id
    size: '${{ values.size }}'
    database: '${{ values.database }}'
    username: 'unused'
    password: databasePassword
  }
}
{%- endif %}
{%- if values.objectStorage %}

// Building block: object-storage.
resource files 'Radius.Storage/objectStorage@2025-08-01-preview' = {
  name: '${{ values.name }}-files'
  properties: {
    environment: environment
    application: app.id
    containerName: '${{ values.containerName }}'
  }
}
{%- endif %}
{%- if values.secretStore %}

// Building block: secret-store. The block is a vault, not a set of values.
// The type requires data: keep it empty; the recipes refuse values.
resource secretStore 'Radius.Security/secrets@2025-08-01-preview' = {
  name: '${{ values.name }}-secrets'
  properties: {
    environment: environment
    application: app.id
    data: {}
  }
}
{%- endif %}

resource workload 'Radius.Compute/containers@2025-08-01-preview' = {
  name: '${{ values.name }}'
  properties: {
    environment: environment
    application: app.id
    containers: {
      main: {
        image: '${{ values.image }}'
        ports: {
          http: {
            containerPort: ${{ values.port }}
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
{%- if values.postgresql or values.objectStorage %}
    // A connection injects CONNECTION_<NAME>_<PROPERTY> variables, such as
    // CONNECTION_DATABASE_HOST and CONNECTION_FILES_ENDPOINT.
    // No connection to secretStore, as in radius/app/demo.bicep: the block
    // has no Kubernetes Secret for the containers recipe to reference.
    connections: {
{%- if values.postgresql %}
      database: {
        source: database.id
      }
{%- endif %}
{%- if values.objectStorage %}
      files: {
        source: files.id
      }
{%- endif %}
    }
{%- endif %}
  }
}
