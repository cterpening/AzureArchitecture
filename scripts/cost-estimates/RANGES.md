# Workload comparisons for incomplete estimates

Start with a deployment in the [workload review](../../catalog/cost-workload-review.csv). Filter the [500 comparison rows](../../catalog/cost-workload-ranges.csv) by the same `Path` and then by `Driver`. Read `Assumptions` and `Exclusions` beside each quantity. **Do not sum these rows.** They include alternatives, shared allowances, overlapping usage and different time periods.

The examples use repository settings and explicitly modeled activity. They contain no customer usage, forecast or deployed benchmark results. The [published estimates](../../catalog/cost-estimates.csv) and their scope are unchanged.

| Treatment | Rows | How to use the figure |
|---|---:|---|
| Replacement | 211 | Substitute one illustration for the relevant published subtotal. This includes 201 log and vault comparisons, four sandbox profiles, four diagnostic profiles and two Payment HSM relocation scenarios. |
| Component | 116 | Compare the stated charge in isolation. Check the owner, subscription, grants, time period and any overlap before combining it with other evidence. |
| Quantity only | 173 | Use the units to size or request a quote. The blank USD field represents an unknown charge, even where the measured quantity would be zero. |

Each of the 89 paths has at least two case-specific rows beyond the common log comparison. A pair can describe different parts of one installation, such as requested CPU and memory. A range of examples does not establish a minimum, maximum or likely production bill. Six of the 22 blocked paths have illustrative component charges in this table. Use the [interactive quote inputs](QUOTES.md) for the remaining 16. They can price selected services for 15 and accept site costs for the local edge case. All 22 still lack a supported deployment subtotal. The other 67 paths retain their limited published scope.

`MonthlyUSD` uses the [retail snapshots](RATE_WATCH.md). Positive amounts below one cent retain their precision. Other figures are rounded to cents, half up. A numeric zero applies only to the stated calculation. An ineligible messaging plan is omitted. Use the [messaging tool](MESSAGING.md) for the reason. No currency conversion, support plan, discount or tax is assumed.

## Comparisons worth checking first

| Case | What changes | Monthly USD for the stated scope |
|---|---|---:|
| [Enterprise share](NETAPP_WORKLOADS.md) | 55.5 GiB of 10-minute replication, with room on both sides, one full pool or two full pools | 7.77 / 309.02 / 610.27 |
| [Stock requests](STOCK_REQUESTS.md) | Both Container Apps at minimum idle with grants or maximum active with grants already used | 22.03 / 236.52 |
| [Web PubSub](MESSAGING.md) | One Standard unit, 20,000 or two million billable messages every day for 30 days | 48.30 / 78.30 |
| [Notification Hubs](MESSAGING.md) | 110 million pushes, 200,000 devices, one Basic or Standard namespace | 110.00 / 1,125.00 |
| [Sandbox](SANDBOX.md) | Linux profile with 160 or 730 billable VM-hours. Network resources stay allocated. | 285.85 / 340.57 |
| [Payment HSM](EVIDENCE.md) | Relocate the workspace and one or two devices to East US. Keep 10 GB of total logs. | 2,055.50 / 4,099.50 |

The [calculator checks](MESSAGING.md#independent-calculator-checks) reproduce the two messaging examples above. Other rows use offline formulas, checked-in scenarios or operating quantities. Retail API validation checks the meter and price. It cannot verify how much a deployment consumes.

## Reading the inputs

- **Monitoring.** The [synthetic log traces](pilots/INGESTION.md) represent 5.184 or 6.624 billable GB in 30 days before allowances. Use the burst twice to compare zero and 5 GB of previous shared usage. These are sensitivity inputs for all 67 limited paths. They make no assertion about installed containers. Apply the workspace region and configured retention to a steady monthly volume, with 31 days included. The four inventories with a vault retain the medium 10,000 secret operations. [Replace the traces with measurements](WORKLOADS.md) when available.
- **Regional and retention checks.** Attestation and WAF governance compare 0.1 and 1 GB per day of billable diagnostics under 30 and 90 days of configured retention respectively. Confirm diagnostic routing first. For Payment HSM the [support guide](https://learn.microsoft.com/en-us/azure/payment-hsm/support-guide) lists East US. The alternative uses $2.80 per device-hour for 730 hours and $11.50 of combined log ingestion. Obtain provider and eligibility confirmation before relying on this relocation.
- **Containers and AI.** [AKS requests](AKS_WORKLOADS.md) identify resource demand. The GitOps extra node is conditional on scheduling. [AI routing trials](pilots/AI.md) use synthetic token counts at 1,000 and 10,000 identical turns. For failed calls compare both token assumptions when they differ. For stock requests pool compute grants across the two services once.
- **Transactions.** [Document Intelligence, Maps and Consumption Logic Apps](USAGE.md) use the selected meter's own unit and prior volume. Round a five-by-ten route matrix to 13 transactions per request before multiplying by calls. For the [incident playbook](../../security/azure-sentinel-siem/incident-response/README.md), the rule defaults to disabled. An enabled pilot with an approval rerun uses two successful runs of HTTP and Compose for four built-in actions per completed case. The managed trigger and automation jobs remain separate.
- **Continuity.** The [backup examples](EVIDENCE.md#vm-backup-and-recovery) compare one VM at 50, 51, 500 and 501 GB before compression. Hold vault storage at an independent 500 GB-months. The matching AVM templates select geo-redundancy. Model RA-GRS for cross-region restore and GRS otherwise. Verify the effective vault settings and protected items. For December 2026, each protected VM starting December 1, November 15 or October 1 incurs 0, 16 or 31 paid days. Only the [multitier fixture](../../devops/site-recovery/terraform/tests/multitier.tftest.hcl) supplies four items. Elsewhere assume one. [Azure VM delta egress](pilots/REPLICATION.md) uses one aggregate quantity for the East US 2 to West US 2 route.
- **Application sizing.** [Application inputs](application_demand.py) separate bot hosting from registration, images from API calls, member nodes from fleet management, scan time from processing units, voice minutes from destination pricing and gross bytes from transfer charges. For Cosmos DB for MongoDB compare a single manually provisioned allocation. The PostgreSQL rows describe the template's undersized coordinator and workers. The HPC Cache and MariaDB quantities are migration inputs. No replacement product, deployability or license entitlement is assumed.
- **Other quantities.** See [workflow payloads and calls](WORKFLOW_DEMAND.md), [companion deployments](COMPANION_DEMAND.md), [operations](OPERATIONS_DEMAND.md), [governance and security](GOVERNANCE_DEMAND.md) and [hybrid, industry and network workloads](INFRASTRUCTURE_DEMAND.md). Source files can establish a polling interval, rule count or configured capacity even when activity, discounts or ownership remain unknown.

## Reproduce offline

Run from the repository root in the [public cost test environment](README.md). The first command checks the tracked file. The second prints a single path. Use the third after reviewing a change to sources or assumptions.

```sh
python scripts/cost-estimates/workload_ranges.py
python scripts/cost-estimates/workload_ranges.py --case storage/netapp-cross-region/enterprise-share
python scripts/cost-estimates/workload_ranges.py --write
python scripts/cost-estimates/run_tests.py --public
```

[Tests](test_workload_ranges.py) check the rendered CSV, coverage, configuration, allowance boundaries, duplicate scenarios, source files and missing prices. All commands operate on local files.
