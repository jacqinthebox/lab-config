# Recipes (scenario B)

Two ways to serve the building blocks through Radius, both kept in this repo so
the PoC can measure the difference.

## 1. Existing module as recipe (primary)

`recipe-pack-azure.bicep` points the built-in Radius resource types straight
at Azure Verified Modules. No wrapper code: Radius maps `parameters` and
`outputs` onto the module, and `{{context.*}}` expressions bring the developer
inputs in.

- `Radius.Data/postgreSqlDatabases` → AVM `avm-res-dbforpostgresql-flexibleserver` 0.3.0
- `Radius.Storage/objectStorage` → AVM `avm-res-storage-storageaccount` 0.11.0

Caveats found while writing this:

- The PostgreSQL module does not create networking. A delegated subnet must
  exist before the recipe runs; the developer provides it as the `subnetId`
  property. Scenario A creates the subnet in the composition — that difference
  is a scorecard finding, not a bug.
- Storage account names must be lowercase alphanumeric and globally unique;
  `st{{context.resource.name}}` fails when the resource name contains dashes.
  The custom recipe below hashes the resource ID instead.
- Replace `<tenant-id>` in the pack before use.

## 2. Custom recipe (comparison)

`terraform/postgresql` is a custom Terraform recipe: it declares `context`,
derives a stable server name from the resource ID, creates the delegated
subnet, DNS zone and link itself, calls the same AVM module, and returns a
`result` object. Validated with `terraform init -backend=false && terraform
validate`. Use it when the pack approach needs logic the module cannot carry.

## What is missing

- **Scenario C is not built.** `app/demo.bicep` runs on the Terraform recipe
  pack, so it is scenario B. Scenario C needs a recipe that creates a
  Crossplane XR.
- **Key Vault has no built-in Radius resource type.** `Radius.Security/secrets`
  stores secret values, not vaults. Serving Key Vault through Radius needs a
  custom Resource Type definition plus a recipe — measurable extra work for
  scenario B, versus one XRD for scenario A.
- The pack references registry modules; for the lab, pin the AVM versions and
  commit. `git::` sources with `?ref=` are the alternative when the module
  lives in this repo instead of the registry.
