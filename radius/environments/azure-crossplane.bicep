// Scenario C: Backstage -> Radius -> Crossplane -> Azure.
// A recipe pack and an environment. Radius models the application; every
// infrastructure recipe creates a Crossplane XR (demo.platform/v1alpha1) in
// the namespace of the environment, waits for Ready and returns the status.
// Crossplane provisions Azure.
//
// Same resource types as scenario B, so app/demo.bicep deploys unchanged.
// Decisions and evidence: docs/decisions/radius.md.
extension radius

@description('Repository that holds the recipes, as host/org/repo. The repository is private: see the prerequisites in radius/README.md.')
param recipesRepo string = 'github.com/jacqinthebox/lab-config'

@description('Git tag or commit SHA of the recipes. No default: a recipe source must be immutable, so never pass a branch name.')
param recipesRef string

@description('Kubernetes namespace of the environment. Must exist.')
param kubernetesNamespace string = 'scenario-c'

@description('Platform default. Radius.Data/postgreSqlDatabases has no such property, so the developer cannot set it.')
param backupRetentionDays int = 10

var crossplaneRecipes = 'git::https://${recipesRepo}.git//radius/recipes/crossplane'

resource pack 'Radius.Core/recipePacks@2025-08-01-preview' = {
  name: 'azure-crossplane'
  properties: {
    recipes: {
      'Radius.Data/postgreSqlDatabases': {
        kind: 'terraform'
        source: '${crossplaneRecipes}/postgresql?ref=${recipesRef}'
      }
      'Radius.Storage/objectStorage': {
        kind: 'terraform'
        source: '${crossplaneRecipes}/object-storage?ref=${recipesRef}'
      }
      'Radius.Security/secrets': {
        kind: 'terraform'
        source: '${crossplaneRecipes}/secret-store?ref=${recipesRef}'
      }
      'Demo.Platform/kubernetesClusters': {
        kind: 'terraform'
        source: '${crossplaneRecipes}/kubernetes-cluster?ref=${recipesRef}'
      }

      // Same recipe as the samples, but pinned; the samples use latest. The
      // tag is the resource-types-contrib commit that Radius edge pins for
      // Radius.Compute in deploy/manifest/defaults.yaml. Radius resolves
      // tag@digest by the digest, so the content cannot move. On 2026-12-14
      // the tags edge and latest pointed to the same digest.
      'Radius.Compute/containers': {
        kind: 'bicep'
        source: 'ghcr.io/radius-project/kube-recipes/containers:581148d94d2fc6a29371db487b52cf69ee6305ae@sha256:371fd884c10131e28b595d76b4109022d8357969ffd846740c9b21a9487e80ec'
      }
    }
  }
}

// No Azure provider and no Azure platform inputs: Radius holds no Azure
// credentials in this scenario. Location, tags, network and the other
// platform inputs live in Crossplane, because the XR interface has developer
// fields only.
resource env 'Radius.Core/environments@2025-08-01-preview' = {
  name: 'azure-crossplane'
  properties: {
    providers: {
      kubernetes: {
        namespace: kubernetesNamespace
      }
    }
    recipePacks: [
      pack.id
    ]
    recipeParameters: {
      'Radius.Data/postgreSqlDatabases': {
        backup_retention_days: backupRetentionDays
      }
    }
  }
}
