# Three offline pricing pilots

**Use these results to decide what to measure before spending money on a deployment.** The tests exercised local code and synthetic workloads. They used no Azure resources or private usage records. Each result is scoped to one cost driver. The catalog keeps its original subtotals and blank amounts.

| Pilot | Local result | What would establish the actual charge |
|---|---|---|
| [AI routing and tokens](AI.md) | A direct turn made two requests. Ambiguity added a selector request. A specialist retry brought the total to four. | Match the endpoint, model version and SKU. Collect input, cached input and output tokens by backend attempt and role. Count unreported attempts separately. |
| [Replication traffic](REPLICATION.md) | Identical write volumes produced 96 KiB to 2,304 KiB of changed blocks at hourly sampling. | Use attributable Azure VM delta egress in GB or NetApp replicated GiB by direction, destination and schedule. |
| [Log ingestion](INGESTION.md) | In the 30-day example, a recurring burst added $3.97. Allocating the entire free allowance elsewhere added $13.80. | Check the billing account allowance first. Reconcile table plan, billability, volume and retention for a representative month. |

The largest difference in the logging example came from who had already consumed the allowance. Check existing billing records before running another load test. For AI, compare representative short and long conversations. For replication, check changed blocks and actual transfers over the same interval before projecting a busy period.

## Try the pilots

From the repository root with Python 3.11 or newer, the following commands use only the standard library. Outputs are JSON. The first three guides explain how to substitute sanitized customer measurements. Keep those files outside the repository. Leave missing quantities unknown.

```sh
python scripts/cost-estimates/pilots/ai_tokens.py --demo
python scripts/cost-estimates/pilots/replication.py experiment
python scripts/cost-estimates/pilots/ingestion.py --demo normal --prior-gb 0
python scripts/cost-estimates/pilots/ingestion.py --demo burst --prior-gb 5
python scripts/cost-estimates/pilots/retention.py --region eastus2 --monthly-gb 10 --days 90 --included-days 31
```

Each pilot uses a public USD snapshot effective December 13, 2026. On December 14, separate [Azure Retail Prices API](https://learn.microsoft.com/en-us/rest/api/cost-management/retail-prices/azure-retail-prices) searches by meter and SKU verified all 12 rate records. Five come from the [published catalog](../../../catalog/cost-rates.csv), four from the [replication rates](fixtures/replication-rates.csv) and three from the [retention rates](fixtures/retention-rates.csv). The comparisons confirm rates for these inputs. They cannot establish current availability, contract terms or a customer's actual usage.

## What the log configuration changes

We screened 287 published log ingestion examples using the [native inventory reader](../inventory.py). The [retention review](retention-review.csv) lists the 24 examples with workspace settings above 31 days. Of these, 22 specify 90 days and two specify 365. The [Monitor Logs workspace](../../../devops/azure-monitor-logs/terraform/monitoring.tf) sets 90 directly. A 30-day variable elsewhere in the module does not override it.

[Interactive Analytics retention](https://azure.microsoft.com/en-us/pricing/details/monitor/) generally includes 31 days. Eligible Application Insights or Sentinel data can include 90 days. Confirm the actual billing plan and [per-table settings](https://learn.microsoft.com/en-us/azure/azure-monitor/logs/data-retention-configure). Run [retention.py](retention.py) separately for groups with the same plan and allowance. Exclude free tables, Basic and Auxiliary logs, archive, and data with separate billing terms.

Assume constant daily ingestion for at least the retention window. Use billable-class GB **before** the ingestion allowance. Multiply average monthly GB by 12/365 for daily GB, then multiply by days beyond the inclusion and the regional GB-month rate. This is an average steady-state month. New workspaces ramp up, and Azure [calculates retention daily](https://learn.microsoft.com/en-us/azure/azure-monitor/logs/cost-logs). Use actual daily retained quantities for uneven traffic.

| Independent East US 2 examples | Average GB/month | Interactive days | Included days | Additional USD/month |
|---|---:|---:|---:|---:|
| Monitor Logs | 10 | 90 | 31 | 2.33 |
| Same data with 90 days included | 10 | 90 | 90 | 0.00 |
| [PIM](../../../security/pim/terraform/monitoring.tf) or [sovereign landing zone](../../../governance/sovereign-landing-zone/terraform/monitoring.tf) | 10 | 365 | 31 | 13.18 |
| Same 365-day setting with 90 days included | 10 | 365 | 90 | 10.85 |

At 10 GB/month with the full 5 GB ingestion allowance available, East US 2 Monitor Logs would cost **$16.13** for ingestion plus steady-state retention with 31 included days. With 90 days included it stays at **$13.80**. Treat these as alternatives for the same example. Only the retention increment is additional to the existing ingestion line. Using a different volume requires repricing ingestion too.

The CSV follows the [four usage sizes](../SIZING.md#four-usage-examples) for 31 included days and adds the 90-day alternative at medium size. No deployment totals are summed. For a repeatable source check, install the [repository dependencies](../README.md#reproduce-one-inventory) and run the following. Pass `--write` to the first command only to update the separate CSV after reviewing configuration or rate changes.

```sh
python scripts/cost-estimates/retention_review.py
python -m unittest discover -s scripts/cost-estimates -p "test*.py"
```
