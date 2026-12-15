# Quantities for seven companion deployments

[companion_demand.scenarios()](companion_demand.py) returns 17 reproducible rows.
These figures describe capacity, activity or configured alert boundaries. Each deployment
still needs workload evidence before a cost can be assigned. Compare alternatives separately.

| Deployment | What the source establishes | Illustrative demand | Still needed |
| --- | --- | --- | --- |
| [Azure Local desktops](../../compute/azure-virtual-desktop/azure-local/main.tf) | 10 sessions per pooled host | 10, 11 and 25 concurrent sessions need at least 1, 2 and 3 available hosts | Performance headroom, HA, active vCPU time and existing licenses |
| [SUSE automation](../../industry/sap-on-azure/suse-automation/profile.example.json) | Three distinct VMs for HANA, ASCS and the application server | 4 or 24 hours on every host gives 12 or 72 VM-hours | Extra runtime by VM size, subscription and application entitlements |
| [IMS rehost](../../database/sql-managed-instance/ims-rehost/tests/drill.py) | 17 DL/I trace entries including two expected misses | 1 or 100 clean replays give 17 or 1,700 calls | Actual SQL activity, CPU, log growth and capacity on the existing instance |
| [Power migration](../../hybrid/azure-migrate/skytap-power/transfer.py) | One full image download during verification and another for retrieval | A fresh 10 or 100 GiB image yields 20 or 200 GiB read back | Network path, retries, transactions, retention and regional Power quote |
| [Workload benchmark](../../security/defender-for-cloud/workload-benchmark/controls.json) | Four checks per Linux VM and four per storage account. Both require an owner. | 1 or 10 distinct VM and account pairs yield 8 or 80 review items per pass | Existing plan coverage, applicable scans and remediation |

The [desktop pool](https://learn.microsoft.com/en-us/azure/virtual-desktop/host-pool-load-balancing)
example assumes every host can handle the configured limit. Rehearsal hours can overlap existing
uptime. The IMS trace represents application calls. The image calculation uses 1,073,741,824 bytes
per GiB and excludes uploads and manifests. Network charges depend on the endpoints.

## Subscription budget boundaries

The [monthly alert](../../governance/enterprise-scale-landing-zone/examples/subscription-vending/terraform/main.tf)
compares actual costs with 80% of each approved example budget. The operator is `GreaterThan`.
The [test request](../../governance/enterprise-scale-landing-zone/examples/subscription-vending/fixtures/approved/app-test.json)
sets 500, so actual cost must exceed **400 billing currency units**.
The [production request](../../governance/enterprise-scale-landing-zone/examples/subscription-vending/fixtures/approved/app-prod.json)
sets 1,500, giving a boundary of **1,200 billing currency units**.
[Budget alerts](https://learn.microsoft.com/en-us/azure/cost-management-billing/costs/tutorial-acm-create-budgets)
provide no evidence of actual resource consumption.

## Exchange pilot seat gaps

All four [policies](../../security/pim-conditional-access/exchange-pilot/terraform/main.tf)
share one pilot group. Count distinct members once, apply the
[emergency group exclusion](https://learn.microsoft.com/en-us/entra/identity/conditional-access/concept-conditional-access-users-groups)
and then check existing coverage for each product. The groups and assignments below are synthetic.

| Pilot members | Emergency members | In both | In scope | Exchange Online covered / gap | Entra Conditional Access covered / gap |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 10 | 2 | 1 | 9 | 7 / 2 | 8 / 1 |
| 25 | 3 | 2 | 23 | 20 / 3 | 18 / 5 |

The same person may lack both products. Check suite entitlements before buying seats.
Assess mobile device management and the witness mailbox separately.

Run the [source checks](test_companion_demand.py) from the repository root in the
[public test environment](AUTOMATION.md#reproduce-a-run).

```sh
python -m unittest discover -s scripts/cost-estimates -p test_companion_demand.py
```
