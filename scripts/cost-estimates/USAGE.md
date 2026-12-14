# Estimate missing usage from a monthly count

[usage_meters.py](usage_meters.py) calculates **only the additional meters you enter**. It runs offline with Python 3.11 or later. It reads [34 public USD rate records](usage-rates.csv) for 21 meters and leaves every published estimate unchanged. These three models can help with [four cases in the input review](../../catalog/cost-input-review.csv).

Start from the repository root. Each example below uses hypothetical counts. Replace them with measurements or clearly labeled planning assumptions before relying on a result.

```text
python scripts/cost-estimates/usage_meters.py MODEL --usage METER QUANTITY PRIOR
```

- `QUANTITY` is this workload's monthly count before allowances, in individual units. Retention accepts fractional GB-months.
- `PRIOR` is the quantity already allocated to other workloads sharing **that meter and billing period**. A value of `0` explicitly allocates the first tier to this workload. For example, if another workflow used 2,000 of the subscription's 4,000 included actions, pass `2000`. The calculation prices only the new quantity at the remaining rates.
- Repeat `--usage` for different meters. Combine repeated use of the same meter before running. If the shared balance is unknown, compare separate scenarios with the allowance available and exhausted.
- The JSON shows the meter ID, usage in each band, price per individual unit and exact incremental monthly USD. Keep full precision until the final budget. Omitted meters remain unknown. Check for overlap with other estimates before adding a result.

## Logic Apps Consumption in East US 2

Use the [Consumption workflow](../../integration/azure-logic-apps-consumption/terraform/azure-logic-apps-consumption.tf) or the workflow component of the [incident response playbook](../../security/azure-sentinel-siem/incident-response/terraform/main.tf). Confirm the latter's [test location](../../security/azure-sentinel-siem/incident-response/terraform/tests/response.tftest.hcl) against the planned region.

```sh
python scripts/cost-estimates/usage_meters.py logic --usage actions 6000 2000 --usage standard 800 0 --usage retention 1.5 0
```

This adds **$0.38**. Of 6,000 built-in executions, 2,000 use the remaining allowance and 4,000 cost $0.10. Standard connectors add $0.10 and run history adds $0.18.

Use [Consumption billing metrics](https://learn.microsoft.com/en-us/azure/logic-apps/logic-apps-pricing) to separate built-in triggers and actions (`actions`) from managed connector executions (`standard` or `enterprise`). Include billable polling, retries and loop iterations. Count each execution under its applicable rate once. Use `retention` for run history in GB-months. See [Logic Apps pricing](https://azure.microsoft.com/en-us/pricing/details/logic-apps/) for the plan and allowance. Other costs can include integration accounts, agent tokens, Sentinel ingestion, Automation jobs and external storage.

## Document Intelligence S0 in East US 2

The [Form Recognizer account](../../ai-ml/azure-form-recognizer/terraform/azure-form-recognizer.tf) uses S0. Use [billable pages by model](https://azure.microsoft.com/en-us/pricing/details/document-intelligence/) for online pay-as-you-go inference. There is no F0 allowance on this account.

```sh
python scripts/cost-estimates/usage_meters.py documents --usage read 3000 999000 --usage prebuilt 200 0
```

This adds **$4.70**. Read charges $1.50 for the first 1,000 new pages up to the million-page threshold and $1.20 for the next 2,000. The 200 prebuilt pages add $2.00.

Use `read`, `prebuilt`, `classify` or `custom` for pages billed to Read, prebuilt models, custom classification or custom extraction, respectively. Count extra `addons` or `query-fields` pages only when billed separately. Exclude training, batch processing, generative extraction and commitment purchases from this model.

## Azure Maps Gen2, Global

The [Maps account](../../industry/azure-maps/terraform/maps.tf) uses the [G2 SKU](../../industry/azure-maps/terraform/variables.tf). Its global meters are separate from the regional logging workspace.

```sh
python scripts/cost-estimates/usage_meters.py maps --usage search 2000 4000 --usage routing 1130 0
```

This adds **$5.085** before rounding. Search bills 1,000 additional transactions after its 5,000 allowance. Routing bills 130 after its separate 1,000 allowance.

Use [transaction counts by meter](https://learn.microsoft.com/en-us/azure/azure-maps/understanding-azure-maps-transactions) before free bands. For example, 15 eligible tiles generate one transaction. A route matrix with 5 origins and 10 destinations generates 13 routing transactions after rounding up. Remove nonbillable requests. The [Gen2 price table](https://azure.microsoft.com/en-us/pricing/details/azure-maps/) notes that volume discounts can start at 100,000 transactions per month. Ask sales for pricing at those volumes. The tool applies public rates and stops at 500,000 combined transactions per entered meter, including prior usage.

| Included transactions per meter | Supported inputs |
|---|---|
| 5,000 | `base-tiles`, `traffic-tiles`, `geolocation`, `search`, `timezone` |
| 1,000 | `imagery-tiles`, `weather-tiles`, `static`, `routing`, `traffic`, `weather` |

## Verify the snapshot

The December 13, 2026 snapshot uses public consumption rates verified on December 14 through the [Azure Retail Prices API](https://learn.microsoft.com/en-us/rest/api/cost-management/retail-prices/azure-retail-prices). Each row matched separate meter ID and SKU ID queries in the listed billing region. Compare product, SKU, meter, unit, date and **every** tier when refreshing. A threshold of `5` in a `1K` meter means 5,000 input units. The tool scales both thresholds and prices. Recheck the examples after any rate change.

```sh
python -m unittest discover -s scripts/cost-estimates -p test_usage_meters.py
```
