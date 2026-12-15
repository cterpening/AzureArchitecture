# Service charges for three messaging starters

Run from the repository root in the public cost test environment. The commands read the native Terraform defaults, [USD retail snapshot](../../catalog/cost-rates.csv) and [additional meters](optional-rates.csv) for December 13, 2026. They run offline and do not create resources. The tables use illustrative demand at quota boundaries and a Microsoft example. Replace those inputs with measured counts.

The amounts cover **one service** in East US 2. Choose one column per starter. The [published estimates](../../catalog/cost-estimates.csv) price log ingestion separately. These comparisons exclude diagnostics, data transfer, application hosting and downstream processing. An over-limit plan returns `usd: null` with a reason because it cannot serve the full workload under the modeled quota. Paid tiers require a configuration change. Passing these quota checks does not establish throughput or availability.

## Web PubSub

[Terraform](../../web/azure-web-pubsub/terraform/webpubsub.tf) defines one service and a hub with an event handler. [Defaults](../../web/azure-web-pubsub/terraform/variables.tf) select one Free_F1 unit. Each row below repeats the same **full day** 30 times.

| Peak connections | Outbound messages per day | Free_F1 USD | Standard_S1 USD, one unit |
|---:|---:|---:|---:|
| 20 | 20,000 | 0 | 48.30 |
| 1,000 | 2,000,000 | Over limit | 78.30 |

```sh
python scripts/cost-estimates/messaging_workloads.py pubsub --day 20 20000 --repeat 30
python scripts/cost-estimates/messaging_workloads.py pubsub --day 1000 2000000 --repeat 30
python scripts/cost-estimates/messaging_workloads.py pubsub --day 0 0 --day 2 2000000 --repeat 15
```

Each `--day` supplies peak concurrent connections and the day's **billable outbound message count**. Use [Microsoft's billing model](https://learn.microsoft.com/en-us/azure/azure-web-pubsub/concept-billing-model) to convert traffic in 2 KB units. Include each recipient and calls from the service to upstream webhooks. A 4 KB event sent to an upstream function and broadcast to ten recipients produces 44 KB outbound, or 22 billable messages. Include other outbound traffic too. Small messages accumulate by volume. Inbound traffic and pings are excluded.

[Azure Web PubSub pricing](https://azure.microsoft.com/en-us/pricing/details/web-pubsub/) caps Free at 20 concurrent connections and 20,000 messages each day. Standard supports 1,000 connections and includes one million messages per unit per day. Each full unit-day costs $1.61, with $1 per million excess messages. Specify `--units` for the Standard alternative only, choosing 1, 2, 5, 10, 20, 50 or 100. Keep capacity constant and include idle days. The alternating example costs $48.30 plus $15 in overages because the daily grant does not carry forward. For varying capacity, Azure prorates billing and the grant by unit time. This comparison excludes scaling, partial days, replicas and Premium.

## Notification Hubs

[Terraform](../../integration/azure-notification-hubs/terraform/azure-notification-hubs.tf) hardcodes one Free namespace containing one hub. Compare one full month, assuming **no other same-tier namespaces in the subscription**.

| Active devices | Pushes per month | Free USD | Basic USD | Standard USD |
|---:|---:|---:|---:|---:|
| 500 | 1,000,000 | 0 | 10 | 200 |
| 200,000 | 110,000,000 | Over limit | 110 | 1,125 |

```sh
python scripts/cost-estimates/messaging_workloads.py notifications --devices 500 --pushes 1000000
python scripts/cost-estimates/messaging_workloads.py notifications --devices 200000 --pushes 110000000
```

Count the maximum eligible active devices across all hubs in the namespace and pushes delivered to platform notification services, including fan-out. [Microsoft's pricing and worked examples](https://azure.microsoft.com/en-us/pricing/details/notification-hubs/) place the charge for each namespace and its 500, 200,000 or 10 million device cap at namespace scope. Pushes aggregate **per tier per subscription**. Free allows one million monthly pushes. Basic and Standard include ten million each. When other namespaces share a tier, aggregate their push usage before applying these bands and count a separate base fee for each namespace.

At 110 million pushes, Basic costs $10 plus 100 × $1. Standard costs $200 plus 90 × $10 and 10 × $2.50. Standard includes features such as scheduled pushes, so check feature requirements as well as price. Private Link, availability zones and other add-ons are excluded.

## Independent calculator checks

On December 15, 2026 the [Azure Pricing Calculator](https://azure.microsoft.com/en-us/pricing/calculator/) in East US 2 showed the following monthly USD amounts for one Notification Hubs namespace. The **Additional pushes** field took the total monthly count in millions and applied the included ten million automatically. Enter 110 for the high example. Subtracting ten before entry would apply the allowance twice.

| Total pushes in millions | Basic USD | Standard USD |
|---:|---:|---:|
| 1 | 10 | 200 |
| 10 | 10 | 200 |
| 11 | 11 | 210 |
| 100 | 100 | 1,100 |
| 110 | 110 | 1,125 |

For Web PubSub Standard in the same region, one unit for 720 hours cost $48.30. The calculator displayed a rounded $0.0671 hourly rate. Use the unit subtotal for comparison. With outbound traffic set to 120 million KiB, its expanded calculation showed 60 million messages, 30 million included and $30 extra. The result was **$78.30 monthly** and $939.60 annually, with zero upfront. This agrees with the evenly distributed two million messages per day example. A monthly total alone cannot verify the daily grant for bursty traffic.

## IoT Central

The [application](../../industry/iot-central/terraform/iotcentral.tf) defaults to [ST1](../../industry/iot-central/terraform/variables.tf). **Existing applications only.** Microsoft [closed new applications on September 23, 2026](https://learn.microsoft.com/en-us/azure/iot-central/core/iot-central-evolution). Existing applications can operate through September 20, 2029.

| Active devices | Counted messages in 730 hours | ST0 USD | ST1 USD | ST2 USD |
|---:|---:|---:|---:|---:|
| 2 | 10,000 | 0.644 | 0 | 0 |
| 100 | 600,000 | 46.85478 | 39.91698 | 67.2476 |

```sh
python scripts/cost-estimates/messaging_workloads.py iot --devices 2 --messages 10000
python scripts/cost-estimates/messaging_workloads.py iot --devices 100 --messages 600000
```

Use a **constant hourly peak** of active devices for a representative 730-hour billing period, up to the [200,000 device limit](https://learn.microsoft.com/en-us/azure/iot-central/core/concepts-quotas-limits). Count a registered device from first connection until explicit removal. Include both directions and twin operations, rounding each message up in 4 KB increments. [Microsoft's example](https://azure.microsoft.com/en-us/pricing/details/iot-central/) uses 100 devices sending 6,000 counted messages each. With two devices free, 98 × 730 hours × $0.000537 plus 100,000 excess messages × $0.015 per thousand gives $39.91698 for ST1. These are global hourly retail meters, so multiplying a rounded monthly display price can differ.

| Plan | USD per paid device-hour | Messages per device-month | USD per 1,000 excess |
|---|---:|---:|---:|
| ST0 | 0.000107 | 400 | 0.07 |
| ST1 | 0.000537 | 5,000 | 0.015 |
| ST2 | 0.00094 | 30,000 | 0.015 |

The application pools grants across devices, including free devices. Credits accrue hourly and expire each billing period. These examples assume all usable credits are earned before consumption. Early bursts can cost more, so check hourly records for uneven traffic, fleet changes or partial periods. With one active device, Microsoft lists both per-device accrual and the included allowance for two free devices. If that difference affects the amount, `usdRange` shows the two interpretations and `usd` stays null pending evidence of earned credits. The comparison excludes migration, exports and destination services.
