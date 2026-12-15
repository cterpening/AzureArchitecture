# What changes when you use a Terraform example

The [comparison CSV](../../catalog/cost-terraform-examples.csv) applies **115 checked-in variable files across 108 native deployments** at S, M, L and XL. Compare `MonthlyUSD` with `DefaultMonthlyUSD` on the same row. The latter is the published [scenario](../../catalog/cost-scenarios.csv), including any documented fallback inputs. Each row is an independent alternative. Adding rows would count shared infrastructure and allowances more than once.

Of the 115 profiles, 17 change pricing inputs, including four named variants. The other 98 retain the same priced inputs. Resource changes outside the estimate may still affect a bill. The two profiles with no priced rows keep blank amounts at every size. All 113 priced profiles are partial.

## Examples to review first

| Profile | Published M USD | Example M USD | Reason to review |
|---|---:|---:|---|
| [NetApp Oracle](../../storage/azure-netapp-files/oracle/README.md) | 617.80 | 1,822.80 | The Oracle example adds a dedicated pool. Check quotas and existing pool ownership. |
| [AKS service mesh](../../compute/aks-microservices-service-mesh/README.md) | 364.44 | 644.76 | The example increases VM capacity. Verify the node count and runtime. |
| [Gaming backend](../../industry/gaming-backend/README.md) | 1,253.68 | 1,120.74 | Disabling Front Door, API Management and Web PubSub removes their modeled charges. |
| [Fabric](../../data/microsoft-fabric-analytics/README.md) | 13.98 | 14.17 | The example adds a second hierarchical storage account. Its child container adds no separate account charge. |
| [MLOps](../../ai-ml/mlops-v2/README.md) | 34.29 | 19.08 | The example changes the registry from Standard to Basic and enables a compute instance. **The instance, disk and load balancing are unpriced.** |
| [Document classification](../../compute/functions-durable/examples/classification/README.md) | 14.03 | 24.35 | The profile adds Service Bus and Cosmos DB. Supply actual execution and request volumes. |
| [Agent baseline](../../ai-ml/azure-ai-foundry-agent-baseline/README.md) | 91.49 | 91.16 | The new-deployment example omits the deprecated mini model. |

[Check the storage design](VALIDATION.md#workspace-and-data-lake-compatibility) for MLOps before deployment. Then collect the running hours of the Standard_DS3_v2 instance and a matching regional price. Include the [P10 disk even when stopped](https://learn.microsoft.com/en-us/azure/machine-learning/concept-plan-manage-cost) and review managed networking before comparing the two budgets. For SQL security, placeholder network identifiers can enable endpoint charges without proving the network exists.

For a separate MLOps planning example, assume one Linux DS3 v2 instance in East US 2 and a P10 LRS disk for the month. The [optional DS3 v2 meter](optional-rates.csv) is $0.229 per hour, with the same price on its primary D3 v2/DS3 v2 alias. The [disk](../../catalog/cost-rates.csv) adds $17.92 even if stopped. At 160 running hours the combined uplift is $54.56. At 730 hours it is $185.09. Refresh the VM rate after January 31, 2027 and check disk redundancy. These amounts exclude load balancing, workspace storage changes and training cluster hours.

## How to reproduce it

Run from a Git checkout with the [public test dependencies](AUTOMATION.md#reproduce-a-run).

```sh
python scripts/cost-estimates/example_prices.py
python scripts/cost-estimates/run_tests.py --public
```

1. [Discover](example_prices.py) tracked `*.tfvars.example` files directly inside the catalog's native Terraform roots. This includes 107 standard files and eight named variants. The AVM copies and template outside those roots are separate implementations. The script never uses private `.tfvars` files, runs Terraform or contacts Azure.
2. Apply one file at a time to its declared variables, including variables with defaults. A named variant stands alone. Do not layer a sibling example onto it. Compare the resulting priced inputs as a multiset, preserving repeated identical charges. `ChangedServices` lists affected service IDs, including additions, removals and changes to regions or quantities.
3. Apply the [same size rules](SIZING.md) and [independent pricing](INDEPENDENT.md). The [three extra East US rates](example-rates.csv) cover AKS Standard, ACR Standard and SQL Database S1. The full local suite also replays all 1,988 priced rows with the estimator. Calculate daily and annual amounts before rounding.
4. Reuse a [calculator comparison](VALIDATION.md) only when all populated billing fields and the full product grouping match. The [six extra checks](example-checks.csv) cover fixed charges in AKS baseline, real-time analytics and IoT Hub. They apply at all sizes because the inputs stay constant. They do not raise the published catalog's coverage count.

<!-- example coverage -->
Across the examples, **1,899 rows match** the calculator, 78 have known differences and 11 have only retail checks. Of 452 priced combinations, 377 have calculator matches for every priced row. The remaining 8 combinations are blocked.
<!-- end example coverage -->

`DeploymentRegions` lists locations from the template. A service can bill in another region or globally. `TestInputs` flags three profiles using public test inputs for missing location information. `MappingGaps` counts unresolved expressions and pricing caveats reported by the mapper. It cannot detect every missing deployment input. Credentials, placeholders, quota, regional availability, existing dependencies, grant eligibility and workload volumes still require review. Use each deployment's published cost page for its baseline exclusions and review changed resources separately.
