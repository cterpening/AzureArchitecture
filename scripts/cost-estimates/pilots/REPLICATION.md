# Replication traffic pilot

**Start with measured transfer for one route in one billing month.** The [Site Recovery plan](../../../devops/site-recovery/terraform/site-recovery.tf) specifies 24 hours of recovery points and hourly application-consistent snapshots. Neither setting defines a network transfer interval. The [enterprise share](../../../storage/netapp-cross-region/enterprise-share/terraform/main.tf) defaults to 100 GiB per volume and ten-minute replication. Neither folder contains measured transfers. Treat missing usage as unknown.

Use [replication.py](replication.py) from the repository root with Python 3.11 or later. It makes no network calls. The prices below use the December 13, 2026 USD snapshot. The [four rates](fixtures/replication-rates.csv) matched separate [Retail Prices API](https://learn.microsoft.com/en-us/rest/api/cost-management/retail-prices/azure-retail-prices) meter and SKU queries on December 14.

## Local experiment

```sh
python scripts/cost-estimates/pilots/replication.py experiment
```

Each pattern makes 576 writes of 4 KiB to a fresh temporary file. A simulated day consists of 144 steps with four writes per step. The script rereads the file and sums blocks whose contents differ from the previous observation at each cadence. A block that changes in two successive intervals counts once in each.

| Write pattern | Logical bytes written | Changed bytes every 10 minutes, summed | Changed bytes hourly, summed | Changed bytes daily |
|---|---:|---:|---:|---:|
| Hot, one block rewritten every time | 2,359,296 | 589,824 | 98,304 | 4,096 |
| Mixed, two reused blocks and one new block each step | 2,359,296 | 1,769,472 | 786,432 | 598,016 |
| Spread, a fresh block per write | 2,359,296 | 2,359,296 | 2,359,296 | 2,359,296 |

The same write volume produced a **24-fold difference** between the hot and spread hourly measurements. This explains why a disk write counter alone cannot price replication. The experiment leaves Azure transfer and USD fields null. It does not emulate service change tracking, protocol overhead, compression or transfer timing.

## Azure VM Site Recovery

The [DevOps starter](../../../devops/site-recovery/terraform/variables.tf) and [regional recovery starter](../../../disaster-recovery/site-recovery/terraform/variables.tf) default to East US 2 and West US 2. Confirm actual Azure VM protection and direction first. Keep [AVS](../../../disaster-recovery/site-recovery-avs/terraform/) and other source types outside this calculation.

1. Compare [OS and data disk writes](https://learn.microsoft.com/en-us/azure/site-recovery/azure-to-azure-troubleshoot-replication) with the replication activity window. [Site Recovery compresses outbound data](https://learn.microsoft.com/en-us/azure/site-recovery/site-recovery-cost). Keep source churn separate.
2. From an existing [cost details export](https://learn.microsoft.com/en-us/azure/cost-management-billing/automate/understand-usage-details-fields), isolate the East US 2 Standard Inter-Region Data Transfer meter on the Microsoft network. Reconcile quantities with the workload owner to exclude unrelated egress. Enter only the monthly GB attributable to Azure VM delta replication to West US 2. Leave it unresolved if attribution is unclear.
3. Replace the illustrative quantity and switch to `--basis measured` when verified. The [North America inter-region rate](https://azure.microsoft.com/en-us/pricing/details/bandwidth/) is $0.02 per GB. Here 125.5 GB adds **$2.51**. There is no internet allowance or additional compression multiplier. Review [protected-instance fees](../EVIDENCE.md#site-recovery-to-azure), storage, snapshots, cache, transactions and recovery compute separately.

```sh
python scripts/cost-estimates/pilots/replication.py asr --route eastus2-westus2 --basis illustrative --delta-gb 125.5
```

## Azure NetApp Files

The East US to West US 2 route comes from the [test fixture](../../../storage/netapp-cross-region/enterprise-share/terraform/tests/replication.tftest.hcl). Confirm the [supported region pair](https://learn.microsoft.com/en-us/azure/azure-netapp-files/replication-requirements), original destination and schedule. Use the destination's [Volume replication total transfer](https://learn.microsoft.com/en-us/azure/azure-netapp-files/azure-netapp-files-metrics#volume-replication-metrics) over the month. Difference the cumulative readings within each continuous relationship. Split at resets or direction changes. Convert bytes to GiB by dividing by 1,073,741,824 and reconcile with billed usage.

Separate the initial copy, regular incremental transfers and reverse resynchronization into nonoverlapping GiB amounts. Supply each once, including an explicit zero for a confirmed unused phase. Use `--basis measured` for verified totals. For example, 40 + 15 + 0.5 GiB at $0.14 per GiB adds **$7.77**.

```sh
python scripts/cost-estimates/pilots/replication.py netapp --route eastus-westus2 --basis illustrative --schedule 10minutes --baseline-gib 40 --incremental-gib 15 --resync-gib 0.5
```

The [destination schedule](https://azure.microsoft.com/en-us/pricing/details/netapp/) rates are $0.14 for `10minutes`, $0.12 for `hourly` and $0.11 for `daily`. Azure labels these retail rows `1 GiB/Hour`. The [billing examples](https://learn.microsoft.com/en-us/azure/azure-netapp-files/replication) charge once per replicated GiB over the month. Multiplying by hours again would overstate cost. Reassess replicated volume and recovery requirements if changing frequency. Keep capacity pool expansion separate. Do not apply the Site Recovery bandwidth calculation to the same data.
