# Analytics Logs ingestion pilot

**Replace the $13.80 ingestion example when this evidence is available.** The [Monitor Logs starter](../../../devops/azure-monitor-logs/examples/cost-estimate/README.md) models 10 GB in East US 2 with all 5 GB of the billing account allowance available. The [native configuration](../../../devops/azure-monitor-logs/terraform/azure-monitor-logs.tf) selects Container Insights and VM Insights. It contains no workload rate or measured log volume. The workspace uses [PerGB2018 and 90 days of retention](../../../devops/azure-monitor-logs/terraform/monitoring.tf). The 30-day variable in the same directory does not control that resource.

With `--region eastus2` (the default), `--region eastus` or `--region westus2`, the pilot selects the regional ingestion tiers. The latter two regions share a meter ID. The lookup also checks the region. The [workload review](../WORKLOADS.md) selects the region from the inventory and prices retention and any listed vault alongside the export.

## Offline test

Run [ingestion.py](ingestion.py) with Python 3.11 or later from the repository root. Neither mode connects to Azure. These synthetic schedules test the price sensitivity to bursts and shared usage.

```sh
python scripts/cost-estimates/pilots/ingestion.py --demo normal --prior-gb 0
python scripts/cost-estimates/pilots/ingestion.py --demo burst --prior-gb 0
python scripts/cost-estimates/pilots/ingestion.py --demo burst --prior-gb 5
```

| Synthetic 30-day load | Billable Analytics GB | USD with full grant | USD after 3 GB allocated | USD with grant exhausted |
|---|---:|---:|---:|---:|
| Normal | 5.184 | 0.50784 | 8.78784 | 14.30784 |
| Two-hour burst each day | 6.624 | 4.48224 | 12.76224 | 18.28224 |

The normal schedule assumes 100 ContainerLogV2 records per minute at 1,000 billed bytes each, 20 InsightsMetrics records at 500 bytes each and 40 Perf records at 250 bytes each. The burst adds 400 container records per minute for 120 minutes daily. One synthetic nonbillable heartbeat per minute is excluded. These sizes and event frequencies are assumptions. Raw JSON length cannot establish Azure's billed size.

The burst adds **$3.9744 per month** at this rate. Consuming the whole allowance elsewhere changes either result by **$13.80**. Check the account's actual allowance allocation before running any new load test.

## Use an existing workspace

1. Confirm East US 2, pay-as-you-go Analytics Logs and a complete UTC month. Check the invoice meter. Exclude commitment tiers, Sentinel simplified pricing, negotiated rates and additional benefits from this calculation. Confirm that the workspace serves this deployment or allocate its usage to the intended workloads first.
2. Use the [Usage table](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/tables/usage) from an existing export or run the query below in that workspace. Select a fully reported month and set the portal time range to include it. The query uses the hour bucket boundaries and the **IsBillable** column of Usage. **_IsBillable** on Usage refers to the usage record itself. The Plan field can be empty for [history before mid-May 2026](https://learn.microsoft.com/en-us/azure/azure-monitor/logs/analyze-usage). Verify any missing plans before pricing.
3. Export the six result columns as UTF-8 CSV outside the repository. Preserve unrounded decimal MB to byte precision. Use plain decimal notation without unit suffixes. The query aliases other table names to `Table1`, `Table2` and so on within this export. Do not include customer identifiers, messages or raw records.

```kusto
let first = datetime(2026-11-01);
let nextMonth = datetime_add('month', 1, first);
Usage
| where TimeGenerated >= first and TimeGenerated < nextMonth
| where StartTime >= first and EndTime <= nextMonth
| summarize Quantity = round(sum(Quantity), 6) by DataType, Plan, IsBillable, QuantityUnit
| sort by DataType asc
| extend n = row_rank_dense(DataType)
| project Month = format_datetime(first, 'yyyy-MM'),
    ['Table'] = iff(DataType in ("ContainerLogV2", "InsightsMetrics", "Perf", "Heartbeat", "KubePodInventory"),
                    DataType, strcat("Table", tostring(n))),
    Plan, IsBillable, QuantityUnit, Quantity
```

The accepted header is `Month,Table,Plan,IsBillable,QuantityUnit,Quantity`. Use a single row per table, plan and billability group. The tool reports Basic, Auxiliary and nonbillable volumes separately and rejects a missing billable plan or an empty Analytics sample. Confirm export completeness against Azure's usage and cost view. A partial export can omit days or tables even when the month column is consistent.

```sh
python scripts/cost-estimates/pilots/ingestion.py --usage ../private/monitor-month.csv --prior-gb 3
```

Supply the other eligible GB already allocated to the **same billing account and month** as `--prior-gb`. The 3 above is illustrative. If unknown, compare 0 and 5 to bound the allowance impact. Consolidate this case's share once. Avoid adding per-machine, solution or linked workspace reports to the same table totals. When identifying hosts, reconcile a separate [billable event analysis](https://learn.microsoft.com/en-us/azure/azure-monitor/logs/analyze-usage#query-billable-data-volume-from-event-records) with the monthly totals. Count a genuinely ingested duplicate if it was billed twice.

## Interpretation

For a separate steady-state calculation, see the [retention review](README.md#what-the-log-configuration-changes). The retention calculation needs an average monthly flow. Normalize the number of days in a measured month before using it as a long-run average.

The [saved rates](../../../catalog/cost-rates.csv) for December 13, 2026 charge $2.76 per decimal GB above the remaining [5 GB monthly allowance](https://azure.microsoft.com/en-us/pricing/details/monitor/). The input month supplies volume only. The calculation divides Mbytes by 1,000, subtracts the remaining grant once from the sum and prices the excess. Divide each `byTableGB` amount by `daysInMonth` for its daily average. `monthlyUSD` covers ingestion alone. Retention, separate metrics, export, network traffic and query costs require separate evidence. Verify included retention per table before estimating the 90-day policy.

If no comparable history exists and the range affects a decision, sample one representative host and cluster through normal and peak intervals in an existing isolated environment. Compare billable GB per monitored host-day by table, account for overlapping agents and scale using the planned host-days for each interval. Keep projected quantities distinct from measured totals.
