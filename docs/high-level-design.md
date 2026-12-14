# High-level design: portable workloads across clouds

Status: draft for discussion. Nothing in this design is approved.
Date: 2026-12-14.

This design answers one question.
How does a Dutch government organization deploy a workload to any cloud,
and move it later, when the BIV rating or another reason demands it?

It compares three scenarios and gives a proposal.
The proof of concept in this repo supplies the evidence.
See `docs/poc-architecture-intake.md` and `docs/test-plan.md`.

## Summary

- GitOps and Radius don't compete. GitOps decides how desired state
  reaches a cloud. Radius and Backstage decide how a developer writes
  that desired state. The design keeps both questions apart.
- Git stores the desired state. The reconcilers are the control plane.
  Both must run somewhere that fits the highest BIV rating they manage.
- A tool moves the stateless part of a workload. It doesn't move data.
  Data migration decides how long and how risky a move is.
- Proposal: build on scenario 1, GitOps with a platform API. Add Radius
  on top as scenario 3 only when the proof of concept shows it earns
  its place. Keep it removable.

## Assignment

### Problem

The organization wants to choose a cloud per workload.
The choice depends on the BIV rating: availability (beschikbaarheid),
integrity (integriteit), and confidentiality (vertrouwelijkheid).
The choice can change, also for reasons nobody knows yet.

### Outcome

A team deploys a workload to an allowed cloud without cloud knowledge.
The organization moves that workload to another cloud within an agreed
time, with evidence of what ran where and why.

### Scope

- In scope: workloads on Kubernetes and their backing services, such
  as a database, object storage, and a secret store.
- Out of scope for now: workloads that don't run in containers,
  software as a service, and end-user devices.

### Assumptions to confirm

Each line below is an assumption, not a fact.

- The customer prefers Radius and Backstage as the main interface.
- The customer has a BIV classification scheme that maps to clouds.
- More than one cloud will be available as a landing zone.
- A workload moves as a planned change, not as a live migration.

## Policy context

Checked on 2026-12-14. The policy texts themselves lead, not this list.
Whether each rule binds this organization is still to establish.

- The government-wide cloud policy 2026 asks for an exit plan per
  material cloud service. The plan covers a planned move and an
  unexpected outage, and is reviewed every year. Source: S1.
- The policy advises critical entities against suppliers under
  non-EU jurisdiction for their core tasks. Source: S1, S2.
- Jurisdiction follows the supplier, also in a European data center.
  Source: S1.
- Haven sets one Kubernetes configuration, so an application that
  works on one Haven environment works on all. Source: S3.
- Haven covers Kubernetes hosting. It says nothing about managed
  databases, jurisdiction, or who operates the platform.

The exit plan is the strongest driver.
This design turns the exit plan from a document into a tested path.

## Drivers

The customer sets every threshold. All are open.

| ID  | Scenario                                    | Measure            |
| --- | ------------------------------------------- | ------------------ |
| D1  | Move a workload to another cloud, planned   | Elapsed time       |
| D2  | A provider drops out without warning        | Recovery time      |
| D3  | A BIV rating changes                        | Time to compliance |
| D4  | A team asks for a database                  | Cloud inputs: zero |
| D5  | An auditor asks what ran where, and why     | Time to answer     |
| D6  | Someone deploys to a cloud the rating bans  | Blocked: yes or no |

## Capabilities

These describe what the organization must be able to do.
No product names yet.

| ID  | Capability               | What it does                           |
| --- | ------------------------ | -------------------------------------- |
| C1  | Workload contract        | One description of the app, any cloud  |
| C2  | Service contract         | One request for a database, any cloud  |
| C3  | Placement policy         | Maps a BIV rating to allowed clouds    |
| C4  | Desired state and repair | Stores intent, repairs drift           |
| C5  | Target foundation        | Network, identity, logging per cloud   |
| C6  | Data mobility            | Copies and verifies data between clouds|
| C7  | Identity and secrets     | Works the same on every cloud          |
| C8  | Traffic switch           | Points users at the new location       |
| C9  | Developer front door     | Self-service, with review              |
| C10 | Evidence                 | Shows who changed what, when, and why  |

A workload is portable only when all ten work on two clouds.
C1 and C2 are the part that tools solve well.
C5, C6, and C7 hold most of the work, and no scenario removes it.

## Design principles

1. Developers state what they need, never where or how.
2. Placement is data, not code. A rating and a target sit next to
   the workload, and a policy checks them.
3. Every change to a cloud passes through Git and a review.
4. The platform team owns network, identity, and logging per cloud.
   A building block never creates them. This follows the landing zone
   split between platform and application. Source: S8.
5. Each contract has an owner and a version.
6. A second cloud proves portability. Reading manifests doesn't.
7. Every layer on top of the base is removable.

## Layers

```mermaid
flowchart TB
  dev[Developer] --> door[Front door]
  door -->|pull request| git[Git: desired state]
  git --> rec[Reconcilers]
  pol[Placement policy] --> rec
  rec --> api[Platform API: contracts]
  api --> a[Cloud A foundation]
  api --> b[Cloud B foundation]
  api --> c[Cloud C foundation]
```

- Front door: where a developer asks. Capability C9.
- Git: the only place that holds intent. Capabilities C4 and C10.
- Reconcilers: the control plane. They read Git and act. C4.
- Placement policy: rejects a target the rating doesn't allow. C3.
- Platform API: the contracts from
  `docs/building-block-contract.md`. C1 and C2.
- Foundation: what the platform team prepares per cloud. C5 and C7.

Two points need attention early.

- The Git host is a dependency. A Git host under non-EU jurisdiction
  weakens the whole design for high ratings.
- The control plane manages every cloud. So it needs a location that
  fits the highest rating. One option is a control plane per cloud,
  each reading the same Git. Then no cloud depends on another.

## Scenarios

The three scenarios share the front door, Git, and the foundations.
They differ in who holds the workload contract and who reconciles.

### Scenario 1: GitOps with a platform API

```mermaid
flowchart LR
  bs[Backstage] -->|pull request| git[Git]
  git --> flux[Flux]
  flux --> xp[Crossplane contracts]
  xp --> cloud[Cloud resources]
  flux --> k8s[Kubernetes workloads]
```

- Workload contract: Kubernetes manifests, Haven as the baseline.
- Service contract: Crossplane resource definitions, one composition
  per cloud.
- Placement: the Git path of the cluster, plus a composition selector.
- Backstage is optional. It only opens pull requests.
- In the proof of concept this is scenario A.

### Scenario 2: Radius as the control plane

```mermaid
flowchart LR
  bs[Backstage] --> rad[Radius]
  rad --> rec[Recipes: Terraform or Bicep]
  rec --> cloud[Cloud resources]
  rad --> k8s[Kubernetes workloads]
```

- Workload contract: a Radius application with its connections.
- Service contract: Radius resource types, one recipe per cloud.
- Placement: the Radius environment that the application targets.
- Git holds the files, but Radius holds the deployed state.
- In the proof of concept this is scenario B.

### Scenario 3: Radius on top of GitOps

```mermaid
flowchart LR
  bs[Backstage] -->|pull request| git[Git]
  git --> flux[Flux]
  flux --> rad[Radius]
  rad --> xp[Crossplane contracts]
  xp --> cloud[Cloud resources]
  rad --> k8s[Kubernetes workloads]
```

- Workload contract: a Radius application.
- Service contract: Radius types in front, Crossplane behind.
- Placement: the Radius environment, selected in Git.
- Git stays the only entry. Radius adds the application graph.
- In the proof of concept this is scenario C, with Flux in front.

## Comparison

Facts below come from sources or from offline checks in this repo.
Nothing ran on a cluster or in a cloud.

### Maturity

- Flux: CNCF graduated since 2022-11-30. Source: S4.
- Crossplane: CNCF graduated since 2025-10-28. Source: S5.
- Backstage: CNCF incubating since 2022-03-15. Source: S6.
- Radius: CNCF sandbox since 2024-04-16. Source: S7.
- The proof of concept targets the Radius edge build, which moves
  every day.

Sandbox is the earliest CNCF level.
For a government platform with a long life that's a real risk.
It hits scenario 2 hardest, because there Radius is the control plane.

### Scenario 1 trade-offs

- Strong: two graduated projects, continuous drift repair, one audit
  trail, and no extra state outside Git and the cluster.
- Strong: each cloud gets a composition behind the same contract.
- Weak: no application graph. A developer sees separate resources.
- Weak: the platform team writes and maintains every composition.
- Weak: every cloud needs a Crossplane provider of enough quality.
  That's unverified for the sovereign candidates.

### Scenario 2 trade-offs

- Strong: one application model with connections. Recipes swap per
  environment, so the same application file targets another cloud.
  Source: S9.
- Strong: reuses existing Terraform modules as recipes.
- Weak: sandbox maturity, in the most critical position.
- Weak: `rad deploy` is a push. Whether Radius repairs drift on a
  recipe resource is unverified. Test 3 in the test plan answers it.
- Weak: per the scenario B work, Radius configures only the azurerm,
  aws, and kubernetes Terraform providers. A sovereign cloud needs
  another provider. Reported by the build agent, not rechecked here.

### Scenario 3 trade-offs

- Strong: keeps the GitOps base and adds the application model.
- Strong: Radius can go without touching the cloud resources, because
  Crossplane owns them.
- Weak: most concepts to learn. Two reconcilers own one workload.
- Weak: status crosses two layers. Test 16 in the test plan covers it.
- Open: the Radius source holds a Flux controller that watches a
  `GitRepository` and reads `radius-gitops-config.yaml`. Source: S10.
  So the wiring exists in code. It's untested here.

## How a move works

A move has the same steps in every scenario.
Only steps 2 and 3 differ per scenario.

1. Check that the new cloud is allowed for the rating.
2. Change the placement in Git, through a pull request.
3. The control plane creates the workload and services on the new
   cloud, next to the old ones.
4. Copy the data and verify it.
5. Freeze writes, copy the last changes, and switch the traffic.
6. Keep the old location until the rollback window closes.
7. Remove the old location, also through Git.

Steps 4 and 5 are the hard part, and no scenario automates them.
The data copy depends on the service: a database dump, replication,
or an object copy.
So the design needs one runbook per service contract.

An unplanned exit skips step 4.
Then recovery depends on a backup that lives outside the lost cloud.
That backup is a design requirement, not an option.

## Placement by BIV rating

Placement must be checked by a machine, or it erodes.

- Each workload carries its rating as data in Git.
- Each target carries what it's approved for, set by the platform
  team and the security officer.
- A policy compares both, at review time and again at admission.
- A rating change is a pull request. The policy then flags every
  workload that sits on a target it no longer allows.

The mapping from rating to cloud is a customer decision.
This design only supplies the place to record and enforce it.

## Proposal

This is a proposal, to be tested against the proof of concept.

1. Treat GitOps as the base in every scenario. It isn't one of the
   options. It answers the exit plan and the audit question.
2. Take scenario 1 as the foundation. Both projects are graduated,
   and the contract lives in an open API.
3. Evaluate Radius as a layer on top, as scenario 3. Decide on the
   proof of concept scores, not on preference.
4. Don't put Radius in the control plane position, as scenario 2
   does, while it's a sandbox project.
5. Add a second cloud to the proof of concept. With Azure only, the
   proof shows abstraction, not portability.
6. Write the data runbook for one service early. PostgreSQL is the
   best candidate, because it's the hardest.

Why not Radius alone, when it's the customer's presumed preference?
The application model has real value for developers.
But the portability goal rests on the control plane and the data.
Radius doesn't change the data problem, and its maturity adds risk
at the control plane.
On top of a GitOps base, the customer keeps the value and limits the
risk.

## Risks

| ID  | Risk                                         | Treatment               |
| --- | -------------------------------------------- | ----------------------- |
| R1  | Data migration takes longer than D1 allows   | Runbook, rehearsal      |
| R2  | Contracts shrink to what every cloud offers  | Allow optional features |
| R3  | Radius changes or stalls                     | Keep it removable       |
| R4  | The control plane sits on the wrong cloud    | Decide the topology     |
| R5  | The Git host falls under non-EU jurisdiction | Choose the host early   |
| R6  | A sovereign cloud lacks a usable provider    | Check per candidate     |
| R7  | Identity differs too much per cloud          | Design C7 first         |
| R8  | Portability is claimed but never rehearsed   | Move a workload yearly  |

R2 deserves a decision.
A strict lowest common denominator makes every workload portable and
every cloud equally weak.
The alternative is a portable core plus marked, non-portable extras.

## Open decisions

Each needs an owner and a date.

1. Which organization rules apply: the cloud policy, BIO, or both?
2. What is the mapping from BIV rating to allowed clouds?
3. Which second cloud joins the proof of concept?
4. One central control plane, or one per cloud?
5. Where does Git live?
6. Who owns the contracts, and who approves a new version?
7. Which thresholds apply to drivers D1 to D6?
8. Is Radius a requirement from the customer, or a preference?

## Sources

Checked on 2026-12-14, except S8.

- S1: NeRDS guideline 5, "Gebruik cloud verantwoord en blijf
  wendbaar", last updated 2026-11-24. It summarizes the policy as of
  October 2026 and names the policy texts as leading.
  <https://nerds.digitaledienst.overheid.nl/richtlijnen/cloud/>
- S2: Rijksoverheid news item of 2026-07-03, "Strengere regels voor
  het gebruik van clouddiensten door de Rijksoverheid".
  <https://www.rijksoverheid.nl/actueel/nieuws/2026/07/03/strengere-regels-voor-het-gebruik-van-clouddiensten-door-de-rijksoverheid>
- S3: Haven home page. <https://haven.commonground.nl/>
- S4: CNCF project page for Flux. <https://www.cncf.io/projects/flux/>
- S5: CNCF project page for Crossplane.
  <https://www.cncf.io/projects/crossplane/>
- S6: CNCF project page for Backstage.
  <https://www.cncf.io/projects/backstage/>
- S7: CNCF project page for Radius.
  <https://www.cncf.io/projects/radius/>
- S8: Microsoft Learn, "What is an Azure landing zone?". Last checked
  on 2026-09-24, not today. This source is Azure-specific. Applying
  the split to other clouds is an adaptation.
  <https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/>
- S9: Radius repository, `README.md`, at commit `f30f4c8c1`.
- S10: Radius repository,
  `pkg/controller/reconciler/flux_controller.go`, at commit
  `f30f4c8c1`. Read, not run.

Not checked: the policy texts behind S1, the BIO, and the Haven
compliance of any candidate cloud.
