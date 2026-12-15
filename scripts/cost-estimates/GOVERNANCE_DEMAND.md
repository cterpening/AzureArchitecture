# Governance and security workload quantities

[governance_demand.py](governance_demand.py) adds 41 comparisons for 18 deployments.
The linked configurations establish the rules. The volumes, inventories, time windows and coverage
rates are illustrative. Select one level per comparison. A zero describes only the named activity.
All prices remain blank for these quantities.

## Governance

| Source | Configured behavior | Illustrative quantities |
| --- | --- | --- |
| [Advisor](../../governance/azure-advisor/terraform/advisor.tf) | One email receiver for matching Recommendation events. The criteria contain no severity filter. | 10 or 100 matches yield 10 or 100 email attempts per month. |
| [Blueprint metadata](../../governance/azure-blueprints/terraform/blueprints.tf) | The embedded template has an empty resource list. | Running once for 2 or 20 groups means 2 or 20 metadata runs. Inspect any separately published workload artifacts. |
| [Lighthouse](../../governance/azure-lighthouse/terraform/lighthouse.tf) | Two roles for one principal per delegated subscription | 2 or 20 separate subscriptions give 4 or 40 role entries. |
| [Tag inheritance](../../governance/azure-policy-initiatives/terraform/tag-inheritance.tf) | Off by default. The [tests](../../governance/azure-policy-initiatives/terraform/tests/tag-inheritance.tftest.hcl) cover CostCenter audit and Owner enforcement. | At 5% missing, 100 or 1,000 eligible resources in one group yield 5 or 50 gaps. |
| [Environment tag](../../governance/azure-tags-governance/terraform/azure-tags-governance.tf) | Definition only, with no local assignment | With an external assignment and a tagged parent, 10% missing among 100 or 1,000 resources means 10 or 100 gaps. |
| [Monthly budget](../../governance/cost-management/terraform/budget.tf) | [Default 1,000](../../governance/cost-management/terraform/variables.tf) in billing currency. Forecast must exceed 800 or actual must exceed 1,000. | Forecast 850 and actual 750 give one attempt. Forecast 1,100 and actual 1,050 give two if each qualifying rule fires once. |
| [Management groups](../../governance/management-groups/terraform/management_groups.tf) | Four groups share one [diagnostic destination](../../governance/management-groups/terraform/monitoring.tf). | With 1 or 10 distinct child subscriptions per group, check 4 or 40 subscriptions for actual forwarding. |
| [Policy waiver](../../governance/policy-exemptions/terraform/policy.tf) | Disk encryption audit with [default waiver expiry](../../governance/policy-exemptions/terraform/variables.tf) on December 31, 2026 UTC | Reassess 20 or 200 disks at two per affected VM across 10 or 100 VMs. |
| [Resource Graph](../../governance/resource-graph/terraform/resource_graph.tf) | Saved VM query without a schedule | At 100 rows of 1,000 bytes each, daily and hourly exports yield 3 and 72 decimal MB in 30 days. |
| [Sovereign locations](../../governance/sovereign-landing-zone/terraform/sovereign-landing-zone.tf) | The [default eastus2](../../governance/sovereign-landing-zone/terraform/variables.tf) falls outside the listed US Government regions. | One proposed placement per allowed region gives zero mismatches. Adding 1 or 10 eastus2 placements gives 1 or 10. Verify the cloud and subscription before pricing. |

## Security

| Source | Configured behavior | Illustrative quantities |
| --- | --- | --- |
| [Certificate lifecycle](../../security/azure-key-vault-advanced/certificate-lifecycle/deployment.json) | [Optional](../../security/azure-key-vault-advanced/terraform/certificate-lifecycle.tf) hourly schedule | Zero checks by default. Activation for 1 or 30 full days allows 24 or 720 scheduled checks. Renewals and webhook runs need separate evidence. |
| [Defender plans](../../security/defender-for-cloud/terraform/defender-for-cloud.tf) | Six Standard plan types per subscription | Review 6 or 60 plan selections across 1 or 10 subscriptions. Confirm billable assets and units separately for each plan. |
| [External identities](../../security/entra-external-id/terraform/entra-external-id.tf) | One PremiumP1 B2C directory | At 1,000 active users daily for 30 days, repeating the same cohort yields 1,000 distinct users. Disjoint daily cohorts yield 30,000. |
| [Managed HSM](../../security/key-vault-managed-hsm/terraform/key-vault-managed-hsm.tf) | [Disabled by default](../../security/key-vault-managed-hsm/terraform/variables.tf), one Standard_B1 pool if enabled | Compare 0, 1 or 730 pool-hours. A one-hour window describes part of a pool's lifetime. Confirm the full lifetime and soft-delete period. |
| [Federation](../../security/managed-identity-federation/terraform/identity.tf) | One AKS service account bound to an identity with Storage Blob Data Reader | 2 or 20 pods reading once per minute yield 86,400 or 864,000 reads in 30 days. Check the real issuer and available cluster capacity. |
| [Defender workspace](../../security/microsoft-defender-for-cloud/terraform/microsoft-defender-for-cloud.tf) | Subscription workspace link with no plan declarations | If 80% of 10 or 100 inventoried assets have verified coverage, check the remaining 2 or 20 against effective plans. |
| [Privileged groups](../../security/pim-conditional-access/terraform/pim-conditional-access.tf) | Privileged eligibility needs separate approval. Reader membership alone is outside this comparison. | With 80% covered, 10 or 100 separately approved admins leave 2 or 20 potential entitlement gaps. |
| [Policy landing zone](../../security/policy-governance-landing-zone/terraform/policy-governance-landing-zone.tf) | Mandatory tags and location rules share an assignment. | Per 100 indexed resources, 10 with tag gaps plus 5 location exceptions minus 2 overlapping gives 13 distinct reviews, or 130 per 1,000. |

Use actual activity and notification records, effective assignments and entitlement inventories to
replace the examples. Reviews and gaps are separate from completed remediation jobs. Avoid counting
shared subscriptions or assets again across deployments.

Run the [source checks](test_governance_demand.py) in the [public test environment](AUTOMATION.md#reproduce-a-run).

```sh
python -m unittest discover -s scripts/cost-estimates -p test_governance_demand.py
```
