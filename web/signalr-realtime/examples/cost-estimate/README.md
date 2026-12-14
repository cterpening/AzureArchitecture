# SignalR real-time web cost estimate

**Partial estimate · East US 2 · USD retail · December 13, 2026**

The [Terraform starter](../../terraform/) costs **$61.38 per average month** for capacity if it stays provisioned with one B1 worker. The example traffic and monitoring below bring that to **$105.60**. Actual traffic, log volume and the available billing account allowance are unknown. **Network transfer is unpriced.**

## Cost breakdown

| Component | Quantity and retail rate | Average day | Average month | Year |
|---|---|---:|---:|---:|
| SignalR Standard S1 | 1 unit at $1.61 per day | $1.61 | $48.97 | $587.65 |
| App Service Linux B1 | 1 worker at $0.017 per hour | $0.41 | $12.41 | $148.92 |
| **Provisioned capacity** | **Both services running continuously** | **$2.02** | **$61.38** | **$736.57** |
| Example SignalR overage | 1 million above the daily allowance at $1 per million | $1.00 | $30.42 | $365.00 |
| Example Analytics Logs | 5 paid GB per month at $2.76 per GB | $0.45 | $13.80 | $165.60 |
| **Capacity plus example usage** | **Excludes network transfer** | **$3.47** | **$105.60** | **$1,267.17** |

One run priced all three inventory rows. The capacity subtotal comes from the first two components of the breakdown. The last row includes that subtotal. A 365-day year gives 730 hours and 365/12 unit-days per average month for one continuously provisioned unit. Multiply unrounded monthly costs by 12 for a year and divide the yearly amounts by 365 for a day. Round only for display. Actual calendar months vary.

## What the code establishes

The estimate covers one `dev` deployment from [AzureArchitecture at 126c71d](https://github.com/cterpening/AzureArchitecture/tree/126c71dfd05fe42d563845a3075c002aea912602/web/signalr-realtime/terraform). Bicep and Azure Verified Modules are alternative implementations of this starter.

| Terraform evidence | How it maps to the [import](inventory.csv) |
|---|---|
| [Variables](../../terraform/variables.tf) and [locals](../../terraform/locals.tf) | `location = eastus2`, `environment = dev`, monitoring enabled and 30 days of retention. Use the Terraform region even though the Bicep example creates its group in East US. |
| [SignalR and web app](../../terraform/signalr-realtime.tf) | `Standard_S1` with capacity 1 maps to `Web_SignalR`. The Linux B1 plan maps to `Web_AppServiceLinux`. The [web app shares its plan's compute](https://learn.microsoft.com/en-us/azure/app-service/overview-hosting-plans#cost-of-app-service-plans). Terraform leaves the worker count implicit. |
| [Monitoring](../../terraform/monitoring.tf) | Application Insights and SignalR diagnostics send data to one `PerGB2018` workspace. Combine ingestion once in `Mgmt_LogAnalytics`. The configured 30 days fall within [included retention](https://azure.microsoft.com/en-us/pricing/details/monitor/). |

## Inputs to confirm before budgeting

1. **Provisioning.** Confirm how long the plan and SignalR unit remain allocated and whether they scale. Use provisioned worker-hours and unit-days, including idle time. Check peak connections against [Standard capacity](https://azure.microsoft.com/en-us/pricing/details/signalr-service/).
2. **Messages.** The example assumes 20,000 daily broadcasts from the server to 100 clients, each delivery under 2 KB. That gives 2 million counted messages a day. One million per unit-day are included. Check daily [MessageCount](https://learn.microsoft.com/en-us/azure/azure-signalr/monitor-signalr-reference) and account for [multiple recipients and 2 KB increments](https://learn.microsoft.com/en-us/azure/azure-signalr/signalr-concept-messages-and-connections). The import uses gross monthly millions before the allowance. The estimator subtracts total unit-days across the month. For uneven traffic, check each day's overage separately because quiet days can hide peaks in a monthly average.
3. **Telemetry.** The example assumes 10 GB per month across both sources. Check [workspace usage](https://learn.microsoft.com/en-us/azure/azure-monitor/logs/analyze-usage) for billable Analytics Logs over a representative month. The [first 5 GB are shared across the billing account](https://azure.microsoft.com/en-us/pricing/details/monitor/). If other workloads use the entire allowance, this example understates ingestion by $13.80 per month. Allocate the allowance once when combining estimates.
4. **Network transfer.** Identify destinations and routes for SignalR deliveries and direct web responses. For example, 2 million deliveries of 1,000 bytes each imply about **60.83 GB per average month** of payload before protocol overhead. Compare [SignalR OutboundTraffic](https://learn.microsoft.com/en-us/azure/azure-signalr/monitor-signalr-reference) and [App Service BytesSent](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/supported-metrics/microsoft-web-sites-metrics) with usage records. Separate internal hops from client delivery and confirm [applicable transfer charges](https://azure.microsoft.com/en-us/pricing/details/bandwidth/) and remaining allowances. Traffic counters alone cannot establish billable GB.

## Usage scenarios

Keep one SignalR unit and the Linux B1 worker. Vary only `MessagesMillions` and `IngestedGB` in the [inventory](inventory.csv). These examples assume even daily traffic, the full log allowance and no extra capacity. Check peak limits and price transfer separately.

| Size | Messages/day | Log GB/month | Average day | Average month | Year |
|---|---:|---:|---:|---:|---:|
| S | 500,000 | 2.5 | $2.02 | $61.38 | $736.57 |
| M | 2,000,000 | 10 | $3.47 | $105.60 | $1,267.17 |
| L | 8,000,000 | 40 | $12.19 | $370.90 | $4,450.77 |
| XL | 20,000,000 | 100 | $29.64 | $901.50 | $10,817.97 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) and this pilot's own [rate file](retail.csv). For missing charges or private quotes, follow the [supplemental import guide](../../../../scripts/cost-estimates/SUPPLEMENTAL.md).

## Review the calculation

The [inventory](inventory.csv) uses Terraform resource addresses as row IDs. The [regional rates](retail.csv) preserve four meters and both log ingestion price bands from the [Azure Retail Prices API](https://learn.microsoft.com/en-us/rest/api/cost-management/retail-prices/azure-retail-prices), retrieved December 13, 2026 at 17:27 UTC. Pricing uses USD consumption rates before negotiated discounts and taxes.

To reproduce the snapshot with [AzureCostEstScripts at e0eaa9d](https://github.com/cterpening/AzureCostEstScripts/tree/e0eaa9da2c44371b7ef3d3ebb1193b8ebc104838), run these commands from this folder with its CLI on PATH and a new output filename.

```sh
azure-cost-est preflight -i inventory.csv
azure-cost-est estimate -i inventory.csv --retail-catalog retail.csv -o signalr-eastus2.xlsx --explain
```

The Summary sheet should show three priced rows totaling $105.5975 per month before rounding. A successful import verifies the submitted quantities have matching rates. The open inputs above still require workload evidence.
