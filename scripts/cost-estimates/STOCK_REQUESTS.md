# Stock requests compute scenarios

Use [stock_requests.py](stock_requests.py) offline to price **only the two Container Apps** in the
[stock pilot](../../ai-ml/azure-ai-foundry-agent-baseline/stock-requests/terraform/main.tf).
The [Terraform test](../../ai-ml/azure-ai-foundry-agent-baseline/stock-requests/terraform/tests/stock.tftest.hcl)
uses East US 2. Confirm that the existing environment is in that region and both apps use
Consumption before using these rates. The published estimate remains blocked pending workload evidence.

## Illustrative planning cases

Each of `workflow` and `stockroom` runs 1–3 replicas with 0.5 vCPU and 1 GiB per replica.
The table assumes 730 uninterrupted hours with one revision per app and no rollouts.
It shows unrounded USD for both apps combined. Actual usage is unknown.

| Example | Replicas per app | State throughout | Grants exhausted | Full grants |
| --- | ---: | --- | ---: | ---: |
| `minimum-idle` | 1 | Idle | 23.652 | 22.032 |
| `minimum-active` | 1 | Active | 78.84 | 73.44 |
| `maximum-active` | 3 | Active | 236.52 | 231.12 |

Run from the repository root. The second command uses illustrative input and returns $65.043.

```sh
python scripts/cost-estimates/stock_requests.py --example minimum-idle --grants full
python scripts/cost-estimates/stock_requests.py --workflow 1314000 1314000 --stockroom 2628000 0 --grants exhausted
```

## Using measured input

Replace each pair with gross **active then idle replica-seconds** for that service over 730 hours.
Use whole seconds before grants. Three replicas running for a minute contribute 180 active seconds.
At minimum scale, a replica can be idle only when all containers are running, it processes no HTTP
requests, uses under 0.01 vCPU and receives under 1,000 bytes per second. Startup is active.
When an app scales above its minimum, all its replicas are active. For each app, subtract idle seconds
from 2,628,000. Active replica-seconds must be between that remainder and three times the remainder.

Choose `exhausted` if other usage consumed the subscription grants. Choose `full` only if the apps
can share one complete monthly allowance of 180,000 vCPU-seconds and 360,000 GiB-seconds.
Azure applies grants by calendar month. This planning model rejects partial grants and mixed
active and idle usage with full grants because totals alone cannot determine which rate gets the credit.
See [Azure Container Apps billing](https://learn.microsoft.com/en-us/azure/container-apps/billing).

The script multiplies replica-seconds by allocated resources, subtracts any included quantities
once across both apps and applies the 2026-12-13 East US 2 [active](../../catalog/cost-rates.csv)
and [idle](optional-rates.csv) rates. JSON includes quantities, meter IDs, rates and exact charges.
The [Consumption](https://azure.microsoft.com/en-us/pricing/details/container-apps/) snapshot uses
$0.000024 per active vCPU-second, $0.000003 per idle vCPU-second and $0.000003 per GiB-second
in either state.

Both apps have internal ingress. Only HTTP requests from outside the environment are billable,
so no request charge is modeled. Exclusions include other environment costs, upstream callers,
networking, image registry, model inference, Cosmos DB throughput and storage, and monitoring.

## Calculator cross-check on December 15, 2026

At 0.5 vCPU and 1 GiB in East US 2 Consumption, one pooled entry avoids claiming the subscription allowance twice. The calculator has no maximum replica input. With zero requests and two minimum replicas it showed $23.65 per month ($283.82 annually) and an alternative $22.03 if idle usage consumes the grant first.

To check active compute separately, turn off the minimum and use 60,000 ms per request at concurrency one. These synthetic requests reproduce the target active seconds. The allowance applies once. Both examples stay below the request grant.

| Synthetic requests | Active replica-seconds | USD/month | USD/year |
|---:|---:|---:|---:|
| 87,600 | 5,256,000 | 73.44 | 881.28 |
| 262,800 | 15,768,000 | 231.12 | 2,773.44 |

Leaving two minimum replicas enabled for the first active check also adds a full month of idle time. The resulting $97.09 counts the same seconds twice. Use disjoint active and idle measurements for each app.
