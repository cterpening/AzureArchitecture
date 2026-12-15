# Enterprise share capacity and Teamcenter log ingestion

Use [netapp_workloads.py](netapp_workloads.py) offline with Python 3.11 or later.
These independent scenarios use the [December 13, 2026 USD catalog](../../catalog/cost-rates.csv)
and [supplemental rates](optional-rates.csv). Both deployments still lack measured quantities.
Change `--basis illustrative` to `--basis measured` only with verified inputs.

## Enterprise share

The [Terraform deployment](../../storage/netapp-cross-region/enterprise-share/terraform/main.tf)
adds a 100 GiB SMB volume to each of two existing Premium pools. The
[example sites](../../storage/netapp-cross-region/enterprise-share/terraform/terraform.tfvars.example)
are East US and West US 2. The [daily test](../../storage/netapp-cross-region/enterprise-share/terraform/tests/replication.tftest.hcl)
uses 256 GiB per site. Hourly replication is another permitted setting.

Each row holds the [pilot](pilots/REPLICATION.md#azure-netapp-files) transfer at 40 GiB initial,
15 GiB incremental and 0.5 GiB resync to isolate pricing. Values are exact monthly USD.
Choose one column according to the number of sites short of unassigned capacity.

| Schedule | Quota per site | USD per GiB replicated | Both fit | Grow one pool | Grow both pools |
| --- | ---: | ---: | ---: | ---: | ---: |
| 10 minutes (default) | 100 GiB | 0.14 | 7.77 | 309.02056 | 610.27112 |
| Hourly alternative | 100 GiB | 0.12 | 6.66 | 307.91056 | 609.16112 |
| Daily test | 256 GiB | 0.11 | 6.105 | 307.35556 | 608.60612 |

```sh
python scripts/cost-estimates/netapp_workloads.py share --basis illustrative --schedule 10minutes --quota-gib 100 --primary-free-gib 100 --secondary-free-gib 0 --baseline-gib 40 --incremental-gib 15 --resync-gib 0.5
```

1. Before adding these volumes, subtract **Pool Allocated to Volume Size** from **Pool Allocated Size**
   at each site using [pool metrics](https://learn.microsoft.com/en-us/azure/azure-netapp-files/azure-netapp-files-metrics)
   in GiB. Exclude capacity promised to other workloads. If the quota fits, incremental capacity costs $0.
   Otherwise, assume a [1 TiB increase](https://learn.microsoft.com/en-us/azure/azure-netapp-files/azure-netapp-files-cost-model)
   for 730 hours at $0.000403 per GiB-hour, or $301.25056 per affected pool. Confirm resizing is possible
   and this workload bears that increase. Never add existing pool charges again.
2. Use monthly changes in **Volume replication total transfer**. Split at resets and direction changes,
   divide bytes by 1,073,741,824 and reconcile to billed GiB. Enter nonoverlapping totals for all three
   phases. Use zero for a confirmed unused phase. Reassess churn for each schedule.
3. The [destination meter](pilots/fixtures/replication-rates.csv) and matching route meter must agree.
   Despite the retail label `1 GiB/Hour`, [Microsoft bills each transferred GiB once](https://learn.microsoft.com/en-us/azure/azure-netapp-files/replication).
   The model includes that charge once. Exclusions include backup, cool access, double encryption,
   additional throughput requirements, monitoring, directory services and DFS hosts.

## Teamcenter baseline

The [spoke](../../storage/azure-netapp-files/teamcenter/baseline/main.tf) sends all resource logs from
the web, enterprise and database network security groups to one existing workspace.
Assume that workspace shares the [spoke test region](../../storage/azure-netapp-files/teamcenter/baseline/tests/tiers.tftest.hcl)
of East US 2 for these examples. The [standard usage sizes](sizing.py) apply to the combined total.

| Size | Billable GB before allowance | USD with 5 GB available | USD with allowance exhausted |
| --- | ---: | ---: | ---: |
| S | 2.5 | 0.00 | 6.90 |
| M | 10 | 13.80 | 27.60 |
| L | 40 | 96.60 | 110.40 |
| XL | 100 | 262.20 | 276.00 |

```sh
python scripts/cost-estimates/netapp_workloads.py teamcenter --basis illustrative --workspace-region eastus2 --billable-gb 10 --prior-gb 0
```

Use the actual workspace region. Filter [AzureDiagnostics](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/supported-logs/microsoft-network-networksecuritygroups-logs)
to those three resource IDs and one complete billing month. Sum [`_BilledSize` for billable rows](https://learn.microsoft.com/en-us/azure/azure-monitor/logs/log-standard-columns)
and divide bytes by 1,000,000,000. Supply other eligible GB already allocated in that billing account
as `--prior-gb`. The [5 GB allowance](https://azure.microsoft.com/en-us/pricing/details/monitor/)
applies once. Only pay-as-you-go Analytics ingestion is modeled. Exclude these rows from any other
workspace estimate. Separately price retention, hosts, SQL Server, file storage, application licensing
and networking. The spoke provisions no file capacity.
