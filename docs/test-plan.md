# Test plan

The same tests run for scenario A, B and C, so the scores can be compared.
Each test maps to a goal (DO) or a scorecard category from
`docs/poc-architecture-intake.md`.

No test in this plan has been run yet.

## Common tests (A, B and C)

### Provisioning (DO1, technical feasibility)

1. Roll out each building block through the scenario mechanism.
   Measure: time to ready, number of manual steps, first-time success.
2. Roll out one building block twice, as two instances.
   Measure: do the instances collide on names or shared resources.

### Drift and lifecycle (manageability)

3. Change something by hand outside the scenario, for example the SKU in
   the portal.
   Measure: is the drift repaired, how fast, and how visible is it.
4. Change a developer input, for example `size` from `S` to `M`.
   Measure: update in place or recreate, downtime, state kept.
5. Raise the version of the composition or recipe, and of the provider or
   module.
   Measure: the work for the platform team to publish a new version.
6. Delete the building block and create it again.
   Measure: what happens to the data, do secrets and network come back.

### Governance (DO4)

7. Try a non-compliant request: no tags, public access, a SKU outside the
   presets.
   Measure: is it blocked, by which layer (composition or recipe, policy,
   Azure Policy), and is the error clear.
8. Check per building block that tagging, RBAC, logging and network
   security are correct without extra developer input.

### Secrets and application wiring

9. Connect PostgreSQL and the secret store to a running application.
   Measure: how much configuration the developer writes, how much is
   injected.
10. Rotate the database credential.
    Measure: does the application follow without manual work.

### Failures

11. Provoke a failure: wrong credentials, a SKU that does not exist, a
    quota limit.
    Measure: is the error readable, where do you look, time to recover.
    This is the best proxy for "how much Azure knowledge is needed".

## Scenario-specific tests

### A: Crossplane

12. Authoring: write an XRD and a composition for one new building block.
    Measure: time and lines.
13. Read the status of a half-finished rollout with `kubectl`.
    Measure: can a developer understand it.

### B: Radius

14. Authoring: write a recipe for the same new building block.
    Measure: time and lines, compared with test 12.
15. Application graph: an application with a container, storage and
    secrets.
    Measure: does connection injection work, and does the graph help.

### C: Radius on top of Crossplane

16. Test the seam: Radius models the application, Crossplane provisions.
    Measure: who owns which resource, is the status visible across both
    layers, and how many extra concepts must a developer learn.

## Backstage (DO2)

17. A developer requests a building block in the catalog, a pull request
    is opened, and GitOps rolls it out after the merge.
    Measure the same things per scenario, because the template differs.

## How to record a result

Per test, record:

- time in minutes
- number of files and lines written
- number of cloud-specific values entered
- frustration on a scale of 1 to 5

Then give each scorecard criterion a score of 1 to 5 with one sentence that
points to a test. See `docs/scorecard.md`.
