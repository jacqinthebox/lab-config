# Scorecard

Fill in one score per criterion and per scenario after the tests in
`docs/test-plan.md` have run.
Categories, weights and score meanings come from
`docs/poc-architecture-intake.md`, sections 7 and 8.

No scores are filled in. Nothing has been deployed or tested yet.

## Score meaning

| Score | Meaning |
| --- | --- |
| 1 | Insufficient |
| 2 | Limited use |
| 3 | Sufficient |
| 4 | Good |
| 5 | Excellent |

## Calculation (proposal, to be confirmed)

The intake gives each category a weight and "maximum 15 points", but not
how the two combine.
This proposal makes the weights count:

- category points = sum of its three criteria (3 to 15)
- weighted result = category points / 15 x weight
- scenario total = sum of the weighted results (maximum 100%)
- DO6 is met when one scenario reaches 75% or more

## Scores

A = Crossplane, B = Radius, C = Radius on top of Crossplane.
Each score needs one sentence of evidence that points to a test.

### Cloud agnosticity (25%)

| Criterion | A | B | C | Evidence |
| --- | --- | --- | --- | --- |
| Abstraction level | | | | |
| Reusability | | | | |
| Portability | | | | |

### Developer experience (20%)

| Criterion | A | B | C | Evidence |
| --- | --- | --- | --- | --- |
| Cloud knowledge needed | | | | |
| Self-service | | | | |
| Ease of use | | | | |

### Manageability (15%)

| Criterion | A | B | C | Evidence |
| --- | --- | --- | --- | --- |
| Version management | | | | |
| Lifecycle management | | | | |
| Insight into dependencies | | | | |

### Security and governance (15%)

| Criterion | A | B | C | Evidence |
| --- | --- | --- | --- | --- |
| Policy enforcement | | | | |
| Security baselines | | | | |
| Compliance support | | | | |

### Backstage integration (10%)

| Criterion | A | B | C | Evidence |
| --- | --- | --- | --- | --- |
| Catalog integration | | | | |
| Self-service workflows | | | | |
| User experience | | | | |

### Ecosystem maturity (10%)

| Criterion | A | B | C | Evidence |
| --- | --- | --- | --- | --- |
| Community | | | | |
| Documentation | | | | |
| Adoption | | | | |

### Implementation complexity (5%)

| Criterion | A | B | C | Evidence |
| --- | --- | --- | --- | --- |
| Installation | | | | |
| Maintenance | | | | |
| Learning curve | | | | |

## Totals

| Scenario | Weighted total | Meets 75% (DO6) |
| --- | --- | --- |
| A | | |
| B | | |
| C | | |

## Goals

| Goal | Success criterion | Result |
| --- | --- | --- |
| DO1 | 4 of 4 building blocks operational | |
| DO2 | 3 building blocks self-service through Backstage | |
| DO3 | 80% of the developer inputs are cloud-neutral | |
| DO4 | 100% of the blocks have tagging, RBAC, logging, network security | |
| DO5 | Developers rate ease of use 7 out of 10 or higher | |
| DO6 | One scenario reaches 75% of the maximum score | |

Facts that can be measured without a deployment, such as the number of
cloud-neutral developer inputs, are in the findings sections of
`docs/decisions/`.
