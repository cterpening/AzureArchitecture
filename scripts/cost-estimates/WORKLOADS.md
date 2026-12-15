# Workload evidence for incomplete estimates

For the 16 paths with only quantities in the ranges report, [enter usage and request a quote](QUOTES.md). Each missing input has a field name, unit and next step.

Explore the [modeled comparisons](RANGES.md) for each of these 89 paths. The examples keep service quantities, isolated charges and alternatives to the current subtotal separate.

The [current review](../../catalog/cost-workload-review.csv) lists 22 deployments without a subtotal, then 67 limited to log ingestion or secret operations. Filter by `Path` or `PrimarySource`. The first measurement is only a starting point. Open `Details` for the full list of unpriced items. The [original evidence plan](evidence-plan.csv) retains the history of cases that have gained coverage.

| First source | Blocked | Logs or secrets only | What to collect first |
|---|---:|---:|---|
| Telemetry | 10 | 24 | One complete representative month of the counters and units in the review |
| Inventory | 6 | 23 | Actual host counts, capacity, runtime, region and shared ownership |
| Entitlement | 4 | 4 | Existing coverage and eligible seats or cores |
| Configuration | 1 | 14 | Approved plan, enabled features and selected SKU |
| Quote | 1 | 2 | Dated offer for the applicable site, capacity and term |

## Cases with a material change

- [ExpressRoute](EXPRESSROUTE.md) now has a fixed $145 per month for the 200 Mbps test circuit. Supply the peering zone and outbound GB to calculate transfer. Carrier terms remain separate.
- [Managed HSM](../../security/key-vault-managed-hsm/README.md) is off by default. With all other Key Vault meters set to zero, the December 15 East US 2 calculator quoted one Standard B1 pool at $3.20 for one hour and $2,336 for 730 hours ($28,032 for twelve such months). The [retail meter](optional-rates.csv) agrees. Check the [soft-delete billing period](https://learn.microsoft.com/en-us/azure/key-vault/managed-hsm/soft-delete-overview) before enabling a pool.
- [Sandbox](SANDBOX.md) has three alternative Terraform test plans. The Linux workload example is $340.57 at M including the modeled peering and logs. The default template leaves these optional resources disabled.
- [Stock requests](STOCK_REQUESTS.md) specifies two applications with one to three replicas each. Use actual active and idle replica-seconds for the existing environment. Model tokens, ledger operations, requests and the environment separately.
- The [Site Recovery test](../../devops/site-recovery/terraform/tests/multitier.tftest.hcl) references four existing protected items. If all four qualify for the [replication-to-Azure rate](EVIDENCE.md#site-recovery-to-azure), the protection component alone costs $100 in a full month after the introductory period, or $0 during the first 31 days. Verify original enrollment dates and avoid adding protection already paid by another deployment. Replication traffic, storage and recovery compute are separate.

For other workloads, the offline models cover [Logic Apps, Document Intelligence and Maps](USAGE.md), [backup and recovery](EVIDENCE.md#vm-backup-and-recovery), [AI requests and replication](pilots/README.md) and [supplemental quotes](SUPPLEMENTAL.md). Keep billable quantities, dates and shared allowances consistent across tools. A blank cost remains unknown.

## What the shared log allowance changes

Every limited inventory includes a 10 GB Analytics Logs example at M. Four also include 10,000 secret operations. The published S, M, L and XL examples assume the entire 5 GB ingestion allowance is available. In the [review](../../catalog/cost-workload-review.csv) each `*_NoIngestionAllowanceUSD` column reprices that size with the allowance exhausted and keeps any vault charge. These columns **replace** the corresponding [scenario amounts](../../catalog/cost-scenarios.csv). Never add them together.

At 10 GB with no vault, the monthly charge moves from $13.80 to $27.60 in East US 2 or from $11.50 to $23.00 in East US and West US 2. For a partially used allowance, supply prior eligible GB for the same billing account. The six rows with longer configured retention show [separate increments](pilots/README.md#what-the-log-configuration-changes) for 31 and 90 included days. Add at most one applicable increment. A blank means no extended-retention scenario was calculated. The extra cost depends on gross billable volume before the ingestion allowance.

## Replace an example with a measured month

Use the [public test environment](AUTOMATION.md#reproduce-a-run). Save a [sanitized usage export](pilots/INGESTION.md) outside the checkout. Separate deployments and months. Check the actual workspace region against the catalog, especially where `TestInputs` is Yes. The following synthetic CSV demonstrates the format.

```csv
Month,Table,Plan,IsBillable,QuantityUnit,Quantity
2026-11,Perf,Analytics,true,Mbytes,10000
2026-11,Table1,Basic,true,Mbytes,1600
```

```sh
python scripts/cost-estimates/workload_review.py measure --case devops/azure-monitor-logs --usage ../private/usage.csv --prior-gb 0 --days 90 --included-days 31
```

For this example the output shows 10 GB of Analytics ingestion, 1.6 GB of excluded Basic usage, $13.80 for ingestion and $2.33 for retention. The **$16.13 replacement** excludes Basic usage and all other workload costs. `changeFromMUSD` compares the displayed replacement with the published M example. An explicit zero is accepted. Missing quantities remain unknown.

- Use only [pay-as-you-go Analytics Logs](https://azure.microsoft.com/en-us/pricing/details/monitor/) with one retention policy for the supplied billable Analytics rows. Confirm [included days](https://learn.microsoft.com/en-us/azure/azure-monitor/logs/cost-logs) and [table settings](https://learn.microsoft.com/en-us/azure/azure-monitor/logs/data-retention-configure). Retention models sustained average ingestion over the full window. Check daily volumes for ramps, bursts and recently created workspaces.
- For the four inventories with a vault, also supply `--secret-ops` with the [monthly count of secret operations](https://azure.microsoft.com/en-us/pricing/details/key-vault/). Omit it for log-only inventories. The calculation uses the listed tier and full retail precision. Other key transactions, certificates and Managed HSM charges are excluded.
- The script uses the December 13, 2026 USD snapshot. It reads the private CSV locally, prints JSON and leaves the published files unchanged. Keep private output outside the repository. The separate `review` command regenerates the public CSV using checked-in scenarios only.

```sh
python scripts/cost-estimates/workload_review.py review
python scripts/cost-estimates/run_tests.py --public
```
