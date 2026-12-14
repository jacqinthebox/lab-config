# Backstage: catalog and templates for the PoC

Backstage is the developer portal in front of the three PoC scenarios.
This folder holds what a Backstage instance loads: catalog entities and
software templates.
A developer fills in a form, the template opens a pull request on
`jacqinthebox/lab-config`, and GitOps rolls out the merged change.
No template calls Crossplane, Radius or Azure.

Nothing here has run in a Backstage instance.
All checks are static; `docs/decisions/backstage.md` lists what's verified,
how, and what's still open.

## What's here

```text
backstage/
  catalog-info.yaml        Location: the one file you register
  catalog/
    org.yaml               Group lab-platform-team (placeholder owner)
    system.yaml            System lab-building-blocks
    building-blocks.yaml   one Resource per building block
  templates/
    postgresql/            scenario A: PostgreSqlDatabase XR
    object-storage/        scenario A: ObjectStorage XR
    secret-store/          scenario A: SecretStore XR
    kubernetes-cluster/    scenario A: KubernetesCluster XR
    radius-application/    scenario B and C: app.bicep
    radius-kubernetes-cluster/   scenario B and C: cluster.bicep
  examples/                example renders, written by the static checks
  tests/                   the static checks
```

Each template folder has a `template.yaml` and a `skeleton/` that the
`fetch:template` action renders.

## How a request flows

1. The developer picks a template and fills in the contract inputs plus a
   name.
2. `fetch:template` renders the skeleton into the path it gets in the
   repository.
3. `publish:github:pull-request` opens a pull request with those files.
4. The platform team reviews and merges.
5. Scenario A: Flux applies the folder under
   `gitops/overlays/aks-lab-dev-we-01/apps/<name>/`.
   Scenario B and C: no deployment path exists yet for the merged
   `radius/app/<name>/app.bicep` or
   `radius/types/clusters/<name>/cluster.bicep`.

Two things need attention before you demo this:

- Scenario A needs one line in
  `gitops/overlays/aks-lab-dev-we-01/apps/kustomization.yaml` per request.
  The template can't add it. The pull request description asks the reviewer
  to add it. Decision 4 in the decisions document describes the overlay
  change that removes this step.
- Scenario B and C stop at the merge. See "Not verified or open" in the
  decisions document.

## Register the Location

Add the Location to the `app-config.yaml` of the Backstage instance.
The default catalog rules allow only `Component`, `API` and `Location`, so
the other kinds need a rule.

```yaml
catalog:
  rules:
    - allow: [Component, API, Location, System, Resource, Group, Template]
  locations:
    - type: url
      target: https://github.com/jacqinthebox/lab-config/blob/main/backstage/catalog-info.yaml
```

Until this folder is merged to `main`, replace `main` in the URL with the
branch name.
The other files load through the relative targets of the Location.

## What the Backstage instance needs

- A Backstage release that matches the checks: `v1.57.4`. Other releases can
  work, but the action inputs were read from this tag.
- The scaffolder GitHub module,
  `@backstage/plugin-scaffolder-backend-module-github` version `0.10.4`,
  added to the backend. It provides `publish:github:pull-request`.
  `fetch:template` is built in.
- A GitHub integration for `github.com` that can read this repository (it's
  private) and open pull requests on it:

  ```yaml
  integrations:
    github:
      - host: github.com
        token: ${GITHUB_TOKEN}
  ```

  The token comes from the environment of the Backstage backend, never from
  Git. A classic token needs the `repo` scope. A fine-grained token or a
  GitHub App needs `Contents: Read & write`, `Pull requests: Read & write`
  and `Metadata: Read-only` on `lab-config`.
- A sign-in provider, when you want the requester in the pull request.
  The description prints `user.ref`; with guest access it shows the guest
  user.

## What's not in this repo

- The Backstage deployment itself: no Helm release, no image, no
  `app-config.yaml`, no database, no ingress, no sign-in setup.
- A deployment path for Radius applications.
- Catalog entries for requested instances. The catalog shows the offering,
  not what a team has requested.
- Plugins that show Crossplane or Radius status in Backstage.

## Run the static checks

```bash
cd backstage/tests
npm ci
npm run validate
```

The checks need Node.js, `kubectl` (for `kubectl kustomize`) and network
access to `raw.githubusercontent.com`.
They read the entity schemas and the action sources from the Backstage tag
`v1.57.4`, render every skeleton with the example inputs in
`tests/examples.json`, and write the result to `examples/`.
The scenario A renders are built inside a copy of `gitops/`, validated
against the XRDs in `gitops/base/building-blocks/`, and each form is
compared with its XRD.

Set `BICEP` to a Bicep CLI binary (`v0.45.6` or later) to also compile the
Radius renders with the `bicepconfig.json` files of `radius/`, which point
at the Radius edge extension.
Set `DEMO_PLATFORM_EXTENSION` to include the cluster renders; without it
they're skipped and the output says so.
Set `RADIUS_TYPES_DIR` to a clone of `radius-project/resource-types-contrib`
to validate every compiled resource against its type definition.

```bash
rad bicep publish-extension \
  --from-file ../../radius/types/demo-platform.yaml \
  --target "$TMPDIR/demo-platform.tgz"
BICEP=/path/to/bicep \
  DEMO_PLATFORM_EXTENSION="$TMPDIR/demo-platform.tgz" \
  RADIUS_TYPES_DIR=/path/to/resource-types-contrib \
  npm run validate
```

The PoC follows the Radius edge build, and the tag `edge` floats.
The checks print a note when `radius/` doesn't reference the edge extension,
or pins a digest that `edge` has moved away from.
Rerun them after every change of that reference.

Your editor may report errors in every `template.yaml`: the YAML language
server matches that file name to the AWS SAM schema. Those errors are false.

The renders come from `nunjitsu`, the template engine of the scaffolder, not
from Backstage.

## Test the scorecard criteria

The scorecard category "Backstage-integratie" has three criteria.
Each test below gives a fact to record.
Run them per scenario; scenario B and C share their templates and differ in the
Radius environment.

### Catalog integration

1. Register the Location. Record the number of entities that load without an
   error. Expect 13 from this folder: 1 Location, 1 Group, 1 System,
   4 Resources and 6 Templates.
2. Open the System `lab-building-blocks`. Record whether the four building
   blocks show as its resources.
3. Search for `postgresql`. Record whether the building block and its
   templates show up.
4. Request a block and merge the pull request. Record whether the instance
   shows up in the catalog. Expect no: that's not built.
5. Record whether Backstage shows the status of the instance (ready, failed)
   anywhere. Expect no.

### Self-service workflows

1. Run each template once. Record per template whether the pull request
   opens without help.
2. Count the manual steps between "Create" and a running resource, and who
   does each step. Today for scenario A: review, add the line to the parent
   `kustomization.yaml`, merge.
3. Record the time from "Create" to the pull request, and from merge to a
   ready resource.
4. Change a request (for example size `S` to `M`) and delete a request.
   Record how: no template covers either, so both are a manual pull request.
5. Count the building blocks that a developer can request per scenario with
   no platform engineer typing anything but a review. DO2 asks for three.

### User experience

1. Count the form fields per template and how many of them name a cloud
   concept. The templates ask the contract inputs plus a name.
2. Give a developer who doesn't know Azure the task "get a database for
   your app". Record the time and the questions asked.
3. Enter wrong input (an uppercase name, the image tag `latest`). Record
   whether the form explains the error in words the developer understands.
4. Record the number of tools the developer touches from request to
   connection details: Backstage, GitHub, and whatever shows the outputs.
5. Record whether the developer can find the outputs of a block (for
   example `host` and `port`) without `kubectl` or the `rad` CLI.
