# Decisions: Backstage catalog and templates

Scope: `backstage/**`. Date: 2026-12-14.

Status of the evidence: nothing in this document was tested in a Backstage
instance or on a cluster. No instance and no cluster were available.
"Verified" below means a static check: reading the upstream source at a
pinned version, validating against the upstream JSON schema, rendering with
the upstream template engine, or building with `kubectl kustomize`.
The section "Not verified or open" lists what those checks can't show.

`gitops/` and `radius/` changed while this work ran; other people build them
in parallel. The checks ran against the working tree of 2026-12-14. Rerun
`backstage/tests/validate.mjs` after those folders settle.

Upstream versions used for all checks:

- Backstage release `v1.57.4`, commit `c06dbf8` (the latest release on the
  check date). Paths below are relative to
  <https://github.com/backstage/backstage/tree/v1.57.4>.
- `@backstage/plugin-scaffolder-backend-module-github` `0.10.4` (the version
  in that tag).
- `nunjitsu` `0.7.0` (the version `yarn.lock` of that tag resolves).
- Radius target: the edge build, not a release (changed on 2026-12-14; the
  first round of checks used release 0.62).
  - `radius-project/resource-types-contrib`, branch `main`, commit
    `81f92f8` (2026-12-11), local clone.
  - `radius-project/samples`, branch `edge`, commit `1ebbe80` (2026-12-14),
    local clone.
  - Radius Bicep extension
    `br:ghcr.io/radius-project/bicep-types-radius:edge`. On 2026-12-14 the
    tag pointed at digest `sha256:08c7f57d6a36...aedce`; `radius/` pins
    that digest.
  - Bicep CLI `0.49.2`. `rad` CLI `0.63.0`, commit `9100550`, from
    `ghcr.io/radius-project/rad/linux-amd64:latest`, used only to build the
    extension of the custom type.
- `fluxcd/pkg`, `kustomize/kustomize_generator.go`, commit `5a47c6b`.
- `kubectl` `v1.37.0` with Kustomize `v5.8.1`.

## Decisions

### 1. Templates open a pull request and call no platform API

- Choice: every template renders files and opens a pull request on
  `github.com/jacqinthebox/lab-config`. After review and merge, GitOps rolls
  the change out. No template talks to the Kubernetes API, Crossplane,
  Radius or Azure.
- Why:
  - One path to infrastructure. A request from Backstage and a change by a
    platform engineer go through the same repository, review and controller.
  - Audit trail. Git holds who asked, who approved, what changed and when.
    Branch protection enforces the four-eyes rule outside Backstage.
  - Drift repair. Flux keeps applying what Git says. A resource that the
    portal created through an API has no desired state in Git, so nothing
    repairs it and a cluster rebuild loses it.
  - Least privilege. Backstage holds a GitHub credential for one repository
    and no cluster or cloud credential.
- Alternatives rejected:
  - A scaffolder action that applies the XR to the cluster. It's faster for
    the developer, but it needs cluster credentials in Backstage, skips
    review and leaves Git out of date.
  - A scaffolder action that runs `rad deploy`. Same objections, plus the
    `rad` CLI in the Backstage image.
- Trade-off: a request isn't instant. It waits for a human review and a
  Flux reconcile, and the developer leaves Backstage to follow the pull
  request. The form can't report "ready"; it reports "pull request opened".

### 2. One template per building block for scenario A, two for B and C

- Choice: four templates for scenario A (`request-postgresql`,
  `request-object-storage`, `request-secret-store`,
  `request-kubernetes-cluster`). Two templates for scenario B and C:
  `radius-application` for an application with its blocks, and
  `radius-kubernetes-cluster` for the cluster block.
- Why: in scenario A the unit a developer requests is one XR, so one form
  per block keeps each form to the contract inputs. In scenario B and C the
  unit is a Radius application that declares its blocks, so one form with a
  choice of blocks fits the model. The same Bicep file serves B and C; only
  the Radius environment differs, so no template asks for a scenario.
- Why a second Radius template: the assignment asked for one. The cluster
  block is the custom type `Demo.Platform/kubernetesClusters`, and
  `radius/types/cluster.bicep` keeps it out of the application on purpose,
  because a cluster outlives an application. Without a template for it,
  scenario B and C would offer three of the four blocks through Backstage
  and scenario A four, for a reason that lies in the templates and not in
  the scenarios.
- Alternatives rejected:
  - One scenario A template with a block picker and conditional fields.
    Fewer files, but a longer form and one template to break all four.
  - Separate templates for B and C. They would render the same file.
  - A cluster switch in `radius-application`. It would tie the life of a
    cluster to one application, against the design of the custom type.
- Trade-off: the scenario A templates repeat their steps four times. A
  change to the pull request text touches four files. The forms differ
  between A and B/C, which the scorecard has to judge as a property of the
  scenarios, not as a template flaw.

### 3. Only two actions: fetch:template and publish:github:pull-request

- Choice: the templates use the built-in `fetch:template` and
  `publish:github:pull-request` from the official GitHub module. No custom
  action and no third-party action module.
- Why: both are maintained by the Backstage project, both support the
  scaffolder dry run, and the PoC measures Backstage as it ships.
- Alternatives rejected:
  - `publish:github`: it creates a repository; the PoC needs a change to an
    existing one.
  - Third-party modules that can edit a YAML file in the workspace. They
    would solve decision 4, at the cost of an extra dependency that the
    customer has to assess and patch.
  - A custom action. Not justified before the PoC shows the need.
- Trade-off: the built-in actions can add and replace whole files, but
  can't edit a file that exists in the target repository. That limit shapes
  decision 4 and decision 10.

### 4. Each request is a self-contained folder; the parent wiring is open

Context: Flux applies `gitops/overlays/aks-lab-dev-we-01/apps` as one
Kustomization. Its `kustomization.yaml` lists every app folder under
`resources`. Kustomize has no wildcard for `resources`.

- Choice: a scenario A template renders
  `gitops/overlays/aks-lab-dev-we-01/apps/<name>/` with its own
  `kustomization.yaml` and `xr.yaml`. The folder builds by itself and
  follows the pattern of the existing folders. The template doesn't touch
  the parent `kustomization.yaml`.
- Manual step today: someone adds `- <name>` to
  `gitops/overlays/aks-lab-dev-we-01/apps/kustomization.yaml` on the pull
  request branch before the merge. Owner: the reviewer from the platform
  team. Without that line the merge succeeds and Flux applies nothing; no
  error shows anywhere. The pull request description carries a checklist
  item for it.
- Recommended change to the overlay (owner: the owner of `gitops/` and of
  the Flux Kustomization in the platform stack; not made here):
  1. Delete `gitops/overlays/aks-lab-dev-we-01/apps/kustomization.yaml`.
     With no kustomization file in the path, Flux generates one. Its
     generator adds every sub-folder that has a kustomization file as a
     resource and doesn't descend into it.
  2. Move the label `platform.demo/cluster` to
     `spec.commonMetadata.labels` of the Flux Kustomization `apps`.

  After that change a merged request needs no manual line, and the
  templates need no change.
- Alternatives rejected:
  - Let the template rewrite the parent file. The built-in actions can't
    edit a file; a third-party action could, but two open requests would
    then change the same lines and conflict on merge.
  - A CI job in `lab-config` that regenerates the parent file after merge.
    It works, but it adds a pipeline with push rights to `main`.
  - One Flux Kustomization per request. The Flux Kustomization object needs
    a place in Git too, so the wiring problem only moves.
- Trade-off:
  - Today's wiring keeps the explicit list, and costs a manual step that
    fails silently when forgotten. Scenario A isn't "fully automated" (DO2)
    until the overlay changes.
  - The recommended wiring removes the step and the shared file. It costs
    explicitness: every folder with a kustomization file under `apps/` gets
    applied, and `kubectl kustomize` on the folder no longer equals what
    Flux builds.

### 5. One namespace per request, from the namespace primitive

- Choice: the request name is the folder name, the namespace name and the
  XR name. The folder creates the namespace from
  `gitops/base/primitives/namespace` with a name patch, the way
  `apps/flux-test` does.
- Why: a request stays self-contained. One pull request adds it, deleting
  one folder removes it, and it needs no namespace that someone else must
  create first. Using the primitive means that defaults the platform team
  adds there reach every request.
- Alternatives rejected:
  - A `namespace` form field. It's an extra input outside the contract and
    it fails at apply time when the namespace doesn't exist.
  - A plain `Namespace` manifest in the skeleton. Simpler, but it bypasses
    the primitive.
- Trade-off: an application that needs a database and object storage gets
  two requests and two namespaces, so the outputs land in two places. A
  later design should bind requests to a team or application namespace that
  an onboarding flow creates. Two requests with the same name collide: the
  second pull request shows a changed `xr.yaml` instead of a new one. The
  built-in actions can't check the repository for an existing folder; the
  checklist asks the reviewer.

### 6. The forms ask the contract inputs plus a name, and validate them

- Choice: the scenario A forms ask exactly the developer inputs of
  `docs/building-block-contract.md` and one `name`. The Radius form asks a
  name, a container image and port, and the contract inputs of the chosen
  blocks that the Radius types accept. No form asks a location, network,
  SKU, resource group or identity.
- Why: DO3 and the contract. The name is needed to address the request; it
  isn't a cloud concept.
- Validation: every string input has a `pattern` that allows only safe
  characters. The skeletons quote every string value. Together they stop a
  value from changing the structure of the rendered YAML or Bicep, and stop
  YAML from reading `1.30` as the number `1.3` or `no` as a boolean. The
  scaffolder backend validates the input against the same schema on task
  creation, so the patterns also hold for API calls that skip the form.
- Alternatives rejected: free-text fields with validation left to the XRD.
  A bad value would then surface after the merge, on the cluster.
- Bounds: the forms copy enums, defaults and bounds from the XRDs in
  `gitops/base/building-blocks/` (for example `backupRetentionDays` 7 to
  35), so a wrong value fails in the form and not after the merge.
  `validate.mjs` compares each scenario A form with its XRD and fails when
  they differ.
- Trade-off: the rules live in two places, the form and the XRD. The check
  catches drift only when someone runs it. Some patterns are stricter than
  the XRD (a 40 character name, no double hyphen in a container name).

### 7. Catalog model: Resource entities in one System

- Choice: one `Resource` of type `building-block` per block, grouped in the
  `System` `lab-building-blocks`, owned by the `Group` `lab-platform-team`.
  One `Location` (`backstage/catalog-info.yaml`) registers everything
  through relative targets.
- Why Resource: Backstage defines a Resource as infrastructure a component
  needs to operate. The kind needs only `type` and `owner`, shows in the
  System and in the catalog graph, and lets a component declare
  `dependsOn: resource:default/building-block-postgresql` later.
- Alternatives rejected:
  - `API`: it fits "a contract with inputs and outputs", but the kind
    requires `spec.definition`. That would copy the contract into the
    catalog, or need a definition format that no API plugin renders.
  - `Component`: a building block isn't software that a team builds.
  - No entity, templates only: a developer could then request a block but
    not find it in the catalog.
- Placeholders: owner `group:default/lab-platform-team` and lifecycle
  `experimental`. The Group is defined in `catalog/org.yaml` so that the
  owner resolves in an empty instance; its title says "placeholder".
- Trade-off: a Resource normally means a running thing. Here it means an
  offering, which can confuse once real instances are registered as
  Resources too. The catalog has no relation from a Resource to the
  template that requests it; the link is by naming, tags and description.
  An entity link to the template isn't possible, because link URLs must be
  absolute and the Backstage base URL isn't known here.

### 8. Fixed target repository and cluster

- Choice: `repoUrl` (`github.com?owner=jacqinthebox&repo=lab-config`) and
  the overlay path of cluster `aks-lab-dev-we-01` are constants in the
  templates.
- Why: the lab has one repository and one cluster. A constant is one field
  less, and a developer can't send a request to the wrong place.
- Alternatives rejected: `RepoUrlPicker` and a cluster field. Both add
  inputs that aren't in the contract.
- Trade-off: a second cluster or environment needs a template change, or
  an environment field with a platform-owned list.

### 9. The integration identity opens the pull request

- Choice: `publish:github:pull-request` runs without a `token` input, so it
  uses the credential of the GitHub integration. The pull request
  description names the requester with `${{ user.ref }}`.
- Why: developers need no write access to `lab-config`, and the template
  needs no GitHub sign-in.
- Alternatives rejected: passing the user's OAuth token to the action. The
  pull request author would be the developer, which is a stronger audit
  record, but every developer needs a GitHub account with write access to
  the repository.
- Trade-off: the requester is text in the description, written by
  Backstage, not an identity that GitHub attests. With guest access it's
  the guest user. For a government customer the stronger variant is likely
  required; it depends on the sign-in setup of the real instance.

### 10. The Radius templates scaffold new files and follow radius/

- Choice: `radius-application` renders `radius/app/<name>/app.bicep` with a
  `Radius.Core/applications` resource, one `Radius.Compute/containers`
  resource and the chosen blocks. `radius-kubernetes-cluster` renders
  `radius/types/clusters/<name>/cluster.bicep`. Neither adds a block to an
  existing Bicep file.
- Why new files: the built-in actions can't edit a file (decision 3). A new
  file per request also keeps one request per pull request.
- Why these paths: Bicep reads `bicepconfig.json` from the folder of the
  file or the nearest parent. `radius/bicepconfig.json` declares the Radius
  extension and `radius/types/bicepconfig.json` adds the extension of the
  custom type, so files below those folders compile without a config of
  their own.
- The skeletons copy the conventions of `radius/app/demo.bicep` and
  `radius/types/cluster.bicep`, because the recipes in `radius/` expect
  them:
  - PostgreSQL: `username: 'unused'` and a `@secure()` parameter
    `databasePassword`. The type requires both; no recipe in the repository
    uses them, because the baseline is Entra ID only.
  - Secret store: `data: {}`. The block is a vault; the recipes refuse
    values.
  - Connections from the container to the database and the object storage,
    none to the secret store.
- Secrets: no form has a field for a secret value, so none can reach Git
  through Backstage. The only secure parameter has no default.
- Container resources: the skeleton sets small requests and limits as
  starting values. It sets no probes, because a probe path depends on the
  workload.
- Not offered, with reason: `backupRetentionDays` in the Radius form.
  `Radius.Data/postgreSqlDatabases` has no such property.
- Alternatives rejected: a third-party action that patches an existing
  `app.bicep`. Bicep has no safe structural edit short of a parser.
- Trade-off: adding a block to an existing application is a manual edit of
  `app.bicep`. The form covers "new application", not "one more block".
  The skeletons duplicate conventions of `radius/`; when a recipe changes
  what it expects, the skeleton must follow. The owner of `radius/` didn't
  review the path `radius/types/clusters/`.

### 11. Static checks live next to the templates

- Choice: `backstage/tests/validate.mjs` with pinned dependencies. It reads
  schemas and action sources from the pinned Backstage tag at run time.
- Why: a reviewer can repeat every static claim in this document with one
  command, and a Backstage upgrade is a one-line change of the tag followed
  by a rerun.
- Trade-off: the check of action inputs parses TypeScript source with a
  regular expression. It fails closed when it finds no inputs, but an
  upstream refactor can break it. The check needs network access.

### 12. Radius edge: the templates write no bicepconfig.json

- Choice: the Radius skeletons hold no version and write no
  `bicepconfig.json`. The rendered files use the config files of `radius/`,
  which reference the Radius edge Bicep extension with
  `experimentalFeaturesEnabled.ociEnabled: true`, as the edge samples do.
- Why: one place decides which Radius build the repository follows. A
  config per application would freeze that choice in every request, and a
  later move (edge to a release, or to a new digest) would touch every
  application folder.
- The tag floats. `br:ghcr.io/radius-project/bicep-types-radius:edge` is a
  development tag that gets republished, so the types behind it change
  without notice. A template that compiles today can fail tomorrow, and a
  merged `app.bicep` can stop compiling without a change in this
  repository. On the check date `radius/bicepconfig.json` pinned the edge
  build by digest instead of by tag. That removes the float until someone
  updates the digest, at the price of lagging behind edge.
- What follows edge and what doesn't: the Bicep types follow the reference
  in `radius/`. The Radius control plane on the cluster and the recipes are
  outside `backstage/`; when they run another build than the Bicep types, a
  file can compile and still fail at deploy time.
- Alternatives rejected:
  - A `bicepconfig.json` in the skeleton with the `edge` tag, as each edge
    sample has. Self-contained, but N copies of a floating reference.
  - A released extension (`0.62`, `0.63`). Stable, but not the target the
    PoC owner set.
- Trade-off: the templates depend on two files that `backstage/` doesn't
  own. `validate.mjs` reports when they don't reference the edge extension,
  and when a pinned digest no longer equals the current `edge`.
- Tooling consequence: the edge extension is served from GHCR and needs
  Bicep `v0.45.6` or later (README of the edge samples). Bicep `0.38.33`
  failed to restore it with HTTP 405 (run on an empty cache).

## Verified

Each item: claim, source, how it was checked.
"Schema check" means: validated by `validate.mjs` with `ajv` against the
JSON schema from the tag. "Source read" means: read in the file at the tag.
"Input check" means: `validate.mjs` compared the step inputs with the input
names and required flags it parsed from the action source at the tag.

### Template entity

- `apiVersion: scaffolder.backstage.io/v1beta3`, `kind: Template`,
  required `spec.type` and `spec.steps`, optional `spec.owner`,
  `spec.lifecycle`, `spec.parameters` as a list of forms, steps with `id`,
  `name`, `action`, `input`, and `spec.output.links` (`title`, `url`) and
  `spec.output.text` (`title`, `content`).
  Source: `plugins/scaffolder-common/src/Template.v1beta3.schema.json`.
  How: schema check, 6 templates.
- `${{ parameters.x }}` in steps, `${{ values.x }}` and `{% if %}` in
  skeleton files, `${{ steps.<id>.output.<name> }}` in output.
  Source: `docs/features/software-templates/writing-templates.md`, section
  "The templating syntax".
  How: source read; all expressions rendered with `nunjitsu` `0.7.0`.
- The template engine is `nunjitsu`.
  Source: `plugins/scaffolder-backend/package.json` (`"nunjitsu": "^0.7.0"`)
  and `fetch/templateActionHandler.ts` (`createTemplateRenderer`).
  How: source read.
- `${{ user.ref }}` is in the template context.
  Source: `plugins/scaffolder-common/src/TaskSpec.ts` (`user.ref`) and
  `plugins/scaffolder-backend/src/scaffolder/tasks/NunjucksWorkflowRunner.ts`
  (`user: task.spec.user` in the context).
  How: source read. Rendered with a made-up value only.
- Conditional form fields with `dependencies` and `if`/`then`.
  Source: `docs/features/software-templates/input-examples.md`.
  How: source read. The form itself wasn't rendered.
- `ui:autofocus` on a field.
  Source: `docs/features/software-templates/input-examples.md`.
  How: source read.
- The backend validates parameters against the template schema.
  Source: `plugins/scaffolder-backend/src/service/router.ts`, line 255
  (`validate(values, schema)`).
  How: source read.

### Action fetch:template

- Inputs used: `url`, `targetPath`, `values`. Required: `url`.
  Source:
  `plugins/scaffolder-backend/src/scaffolder/actions/builtin/fetch/template.ts`.
  How: input check and source read.
- A relative `url` (`./skeleton`) resolves against the template location.
  Source: same file (`baseUrl: ctx.templateInfo?.baseUrl`) and the example
  in `writing-templates.md`.
  How: source read.
- File content and file paths are rendered; `values` is the context key.
  Source: `fetch/templateActionHandler.ts`.
  How: source read.

### Action publish:github:pull-request

- Inputs used: `repoUrl`, `branchName`, `title`, `description`,
  `commitMessage`. Required: `repoUrl`, `branchName`, `title`,
  `description`. Outputs used: `remoteUrl`, `pullRequestNumber`.
  Source:
  `plugins/scaffolder-backend-module-github/src/actions/githubPullRequest.ts`.
  How: input check and source read.
- `repoUrl` format `github.com?owner=<owner>&repo=<repo>`.
  Source: the input description in the same file, and `parseRepoUrl` in
  `plugins/scaffolder-node/src/actions/util.ts`.
  How: source read.
- With no `sourcePath` and no `targetPath`, the action commits the whole
  workspace relative to the repository root. That's why `fetch:template`
  renders into the full repository path.
  Source: same file (`fileRoot`, `files`).
  How: source read.
- With no `targetBranchName`, the pull request targets the default branch.
  Source: same file (`base` is set only when the input is given) and the
  README of `octokit-plugin-create-pull-request` ("defaults to default
  branch").
  How: source read.
- With no `token` input, the action uses the integration credential.
  Source: same file (`defaultClientFactory`, `getOctokitOptions`).
  How: source read.
- The module is installed with
  `backend.add(import('@backstage/plugin-scaffolder-backend-module-github'))`.
  Source: `docs/features/software-templates/builtin-actions.md`.
  How: source read.

### Catalog entities

- `Location`, `System`, `Resource` and `Group` with
  `apiVersion: backstage.io/v1alpha1` and the fields used.
  Source: `packages/catalog-model/src/schema/kinds/*.schema.json` and
  `EntityMeta.schema.json`.
  How: schema check, 7 entities. `validate.mjs` also checks names, tags
  and link URLs with the rules from
  `packages/catalog-model/src/validation`.
- `Resource` requires `spec.type` and `spec.owner`; `API` also requires
  `spec.definition`.
  Source: `Resource.v1alpha1.schema.json`, `API.v1alpha1.schema.json`.
  How: source read.
- Relative `spec.targets` resolve against the Location file, and
  `spec.type` is inherited when left out.
  Source: `docs/features/software-catalog/descriptor-format.md`, kind
  Location.
  How: source read.
- The default catalog rules allow only `Component`, `API` and `Location`.
  Source: `plugins/catalog-backend/src/ingestion/CatalogRules.ts`, line 73,
  and `docs/features/software-catalog/configuration.md`, "Catalog Rules".
  How: source read.
- Entity link URLs must be absolute.
  Source: `packages/catalog-model/src/validation/CommonValidatorFunctions.ts`
  (`isValidUrl` uses `new URL(value)`).
  How: source read.
- Token scopes and GitHub App permissions for publishing.
  Source: `docs/integrations/github/locations.md` and
  `docs/integrations/github/github-apps.md`.
  How: source read.

### Rendered output, scenario A

- Each skeleton renders to an XR with `apiVersion: demo.platform/v1alpha1`,
  the right kind, a namespace, and exactly the spec fields of the fixed XR
  interface. `kubernetesVersion: "1.30"` stays a string; it's absent when
  the input is empty.
  Source: `backstage/examples/`, 5 renders.
  How: `validate.mjs` renders with `nunjitsu`, copies `gitops/` and the
  renders to a temporary folder, adds the folders to the parent
  `kustomization.yaml`, runs `kubectl kustomize` on the `apps` folder, and
  compares each XR spec with the expected value in `tests/examples.json`.
- Each rendered XR is valid against its XRD, and each scenario A form
  matches its XRD: same required fields, enums and defaults, bounds inside
  the XRD bounds, and no form field that the XRD lacks.
  Source: `gitops/base/building-blocks/<block>/xrd/xrd.yaml` in the working
  tree (group `demo.platform`, scope `Namespaced`, version `v1alpha1`).
  How: `validate.mjs` validates the XR from the `kubectl kustomize` output
  with `ajv` against `openAPIV3Schema` of the XRD. Control: the same XR
  with size `XL` must fail. This is JSON schema validation, not the
  Kubernetes API server.
- The five renders build together with `apps/flux-test`, so several
  requests that use the namespace primitive don't conflict.
  How: the same `kubectl kustomize` build.
- Flux generates a kustomization when the path has none; a sub-folder with
  a kustomization file becomes a resource and isn't descended into.
  Source: `scanManifests` in
  <https://github.com/fluxcd/pkg/blob/5a47c6b/kustomize/kustomize_generator.go>.
  How: source read. `validate.mjs` builds a second copy with a parent file
  written the way that function would write it. That's an emulation; the
  controller didn't run.
- A Flux Kustomization has `spec.commonMetadata.labels`.
  Source: `api/v1/kustomization_types.go` in `fluxcd/kustomize-controller`,
  branch `main`.
  How: source read.

### Rendered output, scenario B and C

Checked against Radius edge on 2026-12-14. No skeleton needed a change
after the move from release 0.62 to edge: resource types, API version and
every property the skeletons set are the same in both.

- Types, API version and properties used in `app.bicep`:
  `Radius.Core/applications` (`environment`),
  `Radius.Data/postgreSqlDatabases` (`environment`, `application`, `size`,
  `database`, `username`, `password`), `Radius.Storage/objectStorage`
  (`environment`, `application`, `containerName`),
  `Radius.Security/secrets` (`environment`, `application`, `data`),
  `Radius.Compute/containers` (`environment`, `application`,
  `containers.<name>.image`, `.ports.<name>.containerPort`,
  `.resources.requests` and `.limits` with `cpu` and `memoryInMib`,
  `connections.<name>.source`), all at `2025-08-01-preview`.
  Sources and how:
  - Type definitions in `resource-types-contrib` at `81f92f8`:
    `Data/postgreSqlDatabases/postgreSqlDatabases.yaml`,
    `Storage/objectStorage/objectStorage.yaml`,
    `Security/secrets/secrets.yaml`, `Compute/containers/containers.yaml`.
    `validate.mjs` compiles each render to ARM JSON and validates the
    properties of every resource with `ajv` against the schema of its type
    at `2025-08-01-preview`. It also fails on any property name that the
    schema doesn't define, at every nesting level. Result: 7 resources
    valid (5 from the applications, 2 clusters against
    `radius/types/demo-platform.yaml`). `Radius.Core/applications` is built
    into Radius and has no definition in that repository; only the compiler
    checked it.
    Control: with a copy of the definitions where `containerName` was
    renamed and a required property added, the check failed twice.
  - Edge samples at `1ebbe80`, read and compared by hand:
    `samples/sosedoff-pgweb/app.bicep` (application, PostgreSQL with
    `size`, `database`, `username`, `password` from a `@secure()`
    parameter, container with `containers.<name>.image`,
    `ports.<name>.containerPort` and `connections.<name>.source`),
    `samples/demo/app-postgresql.bicep` (the same, plus
    `Radius.Security/secrets` with `data`), and
    `samples/drakkan-sftpgo/app.bicep` (`Radius.Storage/objectStorage` with
    `containerName`). Same types, API version and property names as the
    skeleton.
  - Bicep extension: both example renders compile with Bicep `0.49.2`
    (`bicep build`, `bicep lint`) with no error and no warning, at
    `radius/app/<name>/app.bicep` below verbatim copies of the
    `bicepconfig.json` files of `radius/`. Those referenced
    `br:ghcr.io/radius-project/bicep-types-radius@sha256:08c7f57d6a36...`,
    which was the digest of the tag `edge` at that moment. The same renders
    also compiled with the tag `edge` itself and the config of the edge
    samples.
    Control: a copy with `containerNameX` and with `container` instead of
    `containers` fails with `BCP089`.
- `username` and `password` are required on the PostgreSQL type; `data` is
  required on the secrets type and may be empty; neither type has
  `backupRetentionDays`.
  Source: the two type definitions at `81f92f8`.
  How: source read; the `ajv` check above enforces the required
  properties.
- Differences between the skeleton and the edge samples, all on purpose:
  the samples pass a real user name and password and put values in
  `data`; the skeleton sets `username: 'unused'` and `data: {}`, following
  `radius/app/demo.bicep` (decision 10). The samples have a
  `bicepconfig.json` per sample; the templates write none (decision 12).
- `cluster.bicep`: type `Demo.Platform/kubernetesClusters` at
  `2025-08-01-preview` with `environment`, `size`, `kubernetesVersion` and
  the outputs `apiServer` and `oidcIssuerUrl`.
  Source: `radius/types/demo-platform.yaml` and `radius/types/cluster.bicep`
  in the working tree.
  How: the extension was built from `demo-platform.yaml` with
  `rad bicep publish-extension` (`rad` `0.63.0`), and both example renders
  compile against it and the edge extension at
  `radius/types/clusters/<name>/cluster.bicep` with no error and no
  warning. Their properties pass the `ajv` check against
  `demo-platform.yaml`.
- The skeleton conventions (`username: 'unused'`, `databasePassword`,
  `data: {}`, no connection to the secret store) equal those of
  `radius/app/demo.bicep`.
  How: source read. No recipe ran.

### Checks that fail when they should

Thirteen deliberate errors, each in a scratch copy, each made `validate.mjs`
exit with code 1: an unknown action input, a missing required input, an
undeclared parameter, a Resource without owner, a skeleton value that the
template doesn't pass, an unquoted Kubernetes version, a wrong action name,
an unknown step output, a template missing from the Location, a form bound
below the XRD bound, a misspelled spec field in a skeleton, `container`
instead of `containers` in the Radius skeleton, and a wrong API version on
a Radius type.

## Not verified or open

Not verified:

- No template ran in Backstage. Not shown: that the forms render as
  intended (conditional fields, patterns, error texts), that
  `fetch:template` resolves `./skeleton` in a private repository, that the
  pull request opens, and that `user.ref` holds a useful value.
- The scaffolder dry run (`/create/edit`) wasn't used; it needs an instance.
- No Flux controller ran. The generated-kustomization behavior comes from
  reading `fluxcd/pkg` on `main`. The Flux version of the AKS extension in
  the lab may differ.
- The XRDs were uncommitted work in progress when the renders were checked
  against them. No API server validated an XR, and no composition ran.
- Radius edge is a moving target. The checks describe 2026-12-14: type
  definitions at `81f92f8`, samples at `1ebbe80`, extension digest
  `sha256:08c7f57d6a36...`. The radius owner's comment in
  `radius/bicepconfig.json` names the Radius commit behind that digest; it
  wasn't checked here. Whether the type definitions at `81f92f8` and that
  extension build describe the same Radius build is also not shown; the
  renders pass both.
- No recipe and no control plane ran, so it isn't shown that a rendered
  file deploys. At the last check `gitops/` set the Radius chart version
  `0.42.42-dev`. Whether that chart and the pinned extension digest come
  from the same Radius build wasn't checked; when they differ, a file can
  compile and still fail at deploy time.
- The `rad` CLI used to build the custom type extension was `0.63.0` from
  the GHCR tag `latest`, not an edge build.
- GitHub credentials. `jacqinthebox` is a user account, not an
  organization (GitHub API, checked). The Backstage docs say GitHub Apps
  respect organization installs only, so a GitHub App may not work for this
  repository and a personal access token may be needed. Not tested.
- The repository README says the repository is public; the anonymous GitHub
  API returns 404 for it. The templates don't depend on either, but the
  catalog needs a token to read a private Location.
- Entity links point to `docs/building-block-contract.md` on `main`. The
  file isn't on `main` yet.

Open:

- Parent kustomization wiring (decision 4). Until the overlay changes,
  scenario A has a manual step that fails silently when skipped.
- Deployment of a merged Radius file. Nothing deploys
  `radius/app/<name>/app.bicep` or
  `radius/types/clusters/<name>/cluster.bicep` today. Options, none built
  or tested:
  - `rad deploy` in a CI workflow on merge. It needs the `rad` CLI, access
    to the cluster from the runner, and a source for the secure parameters.
  - Radius GitOps with Flux. Per the Radius docs
    (<https://docs.radapp.io/integrations/gitops/>, read, not tested) the
    Radius controller watches Flux `GitRepository` objects and deploys the
    Bicep files listed in `radius-gitops-config.yaml` in the repository
    root. Three issues to solve first: that file is a shared list, so it
    has the same wiring problem as decision 4; parameters come from a
    `.bicepparam` file in Git, which doesn't fit `@secure()` parameters;
    and the default namespace and resource group derive from the Bicep file
    name, so every entry for an `app.bicep` must set both.
- Source of the secure parameter `databasePassword` at deploy time. The
  type requires it; the recipes don't use it.
- The custom type extension. `cluster.bicep` compiles only where
  `radius/types/demo-platform.tgz` exists. It's a build output that isn't
  in Git, so whatever deploys the file must build it first.
- The path `radius/types/clusters/<name>/`. It was chosen so that Bicep
  finds the config of the custom type. The owner of `radius/` hasn't
  confirmed it.
- Contract mismatches that the Radius templates can't hide:
  - The contract says local authentication is off (Entra ID only). The
    Radius PostgreSQL type requires `username` and `password`, so every
    application carries an unused password parameter.
  - The contract's secret-store is a vault with outputs `vaultUri` and
    `name`. `Radius.Security/secrets` stores secret values and requires
    `data`; the template renders it empty.
  - `backupRetentionDays` isn't available through the Radius template
    (decision 10).
- Change and delete. No template changes or removes a request. Both are
  manual pull requests today. `publish:github:pull-request` has a
  `filesToDelete` input that a delete template could use; not built.
- Requested instances in the catalog, and status in Backstage. Not built.
  Options: render a `catalog-info.yaml` per request and discover it, or a
  Kubernetes or Crossplane plugin in the instance.
- Editor noise. The YAML language server matches the file name
  `template.yaml` to the AWS SAM schema and reports errors on valid
  Backstage templates. The name is the Backstage convention; the errors are
  false.

## Prerequisites

For the Backstage instance:

- Backstage `v1.57.4` or a release whose action inputs still match; rerun
  the checks with the tag of the release in use.
- `@backstage/plugin-scaffolder-backend-module-github` `0.10.4` added to
  the backend.
- `integrations.github` for `github.com` with a credential that can read
  `jacqinthebox/lab-config` and has `Contents: Read & write` and
  `Pull requests: Read & write` on it (classic token: `repo`). The
  credential comes from the environment or a secret store, never from Git.
- `catalog.rules` that allow `System`, `Resource`, `Group` and `Template`
  next to the defaults.
- The Location `backstage/catalog-info.yaml` registered.
- A sign-in provider with a user in the catalog, when the requester must
  show in the pull request.

For the repository and the cluster:

- Branch protection on `main` of `lab-config` with a required review.
  Without it the audit argument of decision 1 doesn't hold.
- The XRDs `PostgreSqlDatabase`, `ObjectStorage`, `SecretStore` and
  `KubernetesCluster` (`demo.platform/v1alpha1`, namespaced) installed
  before the first request merges.
- `radius/bicepconfig.json` and `radius/types/bicepconfig.json` stay where
  they are and reference the Radius edge extension with `ociEnabled`; the
  rendered Bicep files rely on them.
- Bicep `v0.45.6` or later wherever the rendered files are compiled.
- `gitops/base/primitives/namespace` stays at its path and keeps the
  placeholder name `placeholder`; the skeletons patch it.
- A decision on the parent wiring (decision 4) and on the Radius deployment
  path.

## Findings for the PoC scorecard

Facts only. They describe the repository as it is, not a running system.

Catalog integration:

- The catalog holds 13 entities from this folder: 1 Location, 1 Group,
  1 System, 4 Resources and 6 Templates. All pass the upstream schemas.
- The building blocks are the same four entities for all scenarios. The
  catalog has no entity that differs per scenario except the templates.
- Requested instances don't appear in the catalog in any scenario.
- Backstage shows no provisioning status in any scenario.
- No Crossplane or Radius plugin for Backstage was evaluated.

Self-service workflows:

- Scenario A: 4 of 4 building blocks have a template. From "Create" to a
  running resource takes a review, one manual line in the parent
  `kustomization.yaml`, and a merge. With the overlay change of decision 4
  the manual line goes away.
- Scenario B and C: 4 of 4 building blocks have a template: three in
  `radius-application`, the cluster in `radius-kubernetes-cluster`. From
  "Create" the flow reaches a merged Bicep file; no automated step deploys
  it.
- Scenario B and C use the same templates and the same rendered files. The
  Backstage side is identical for both.
- All templates use the same two actions. Scenario A needs nothing in
  Backstage that B and C don't need, and the reverse.
- No scenario has a template for change or delete.
- Secrets: scenario A asks for none. A Radius application with a database
  needs a password parameter at deploy time, from outside Backstage; the
  recipes don't use its value.
- A Radius cluster request compiles only after someone builds the Bicep
  extension of the custom type. Scenario A has no such build step.
- The move from Radius release 0.62 to edge needed no change in any
  template or skeleton. The templates carry no Radius version; the version
  lives in two config files in `radius/`.
- With the floating `edge` tag, whether a rendered file compiles depends on
  the day. Scenario A has no floating reference on the Backstage side.

User experience:

- Form fields, including the name: postgresql 4, object-storage 2,
  secret-store 1, kubernetes-cluster 3. Radius application: 3 fixed fields,
  3 block switches, and up to 3 block fields. Radius cluster: 3.
- No field in any form names a cloud concept. The Radius form asks for a
  container image and port; the scenario A forms don't, because they
  request infrastructure only.
- Input parity between A and B/C is incomplete: `backupRetentionDays`
  exists only in A; a password parameter exists only in B/C (at deploy
  time).
- The developer follows the request in GitHub, not in Backstage, after the
  form closes.
- The scenario A request unit is one block; the B/C request unit is one
  application with its blocks, or one cluster. The forms differ for that
  reason.
