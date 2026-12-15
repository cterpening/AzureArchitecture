# Estimating costs before a deployment

Start with the [evidence plan](evidence-plan.csv). Filter by the exact deployment path. Each row identifies the first source to check, the measurement and its unit. Use [the input review](../../catalog/cost-input-review.csv) for the current subtotal, source configuration and remaining exclusions. A budget needs more than one measurement if several inputs are missing.

We reviewed the [95 cases that lacked workload pricing](https://github.com/cterpening/AzureArchitecture/blob/1dd4cc224e7f3cfe90587c23ef5160441bc2deee/catalog/cost-blockers.md). Two Spring Apps cases now include the running service. Two more include private endpoints and one includes Fleet hub management. See [updated estimates and exclusions](VALIDATION.md#new-partial-estimates-and-exclusions). The [ExpressRoute test circuit](EXPRESSROUTE.md) now includes its fixed fee. Of the remaining 89, 22 have no priced amount and 67 cover only logs or secrets. The [current workload review](WORKLOADS.md) filters out recovered cases and compares the effect of sharing the log allowance. **None requires a new deployment as a first step.** Live functional acceptance has [separate requirements](../../catalog/live-validation-requirements.md).

| First source | Cases reviewed | What to collect |
|---|---:|---|
| Telemetry | 34 | Billable counters from a representative month. Keep their time window and units. |
| Inventory | 30 | Existing resource IDs, capacity, ownership, region and runtime. Count shared capacity once. |
| Configuration | 17 | Resolved plan inputs, enabled options and actual tiers. A policy limit is not a resource count. |
| Entitlement | 9 | Eligible users or cores, license coverage and remaining allowances. |
| Quote | 5 | An offer for the approved location, term and capacity. Record which charges it covers. |

## Start with the largest uncertainties

1. **Resolve eligibility and commercial terms.** Confirm the region and redundancy for [Payment HSM](../../security/azure-payment-hsm/examples/cost-estimate/README.md). Confirm the peering zone and request carrier fees for [ExpressRoute](../../networking/expressroute-vpn-coexist/private-peering/examples/cost-estimate/README.md), the equipment offer for [Operator Nexus](../../industry/azure-operator-nexus/examples/cost-estimate/README.md), and separate vendor offers for [Atlas](../../compute/azure-container-apps-jobs/atlas-private-link/examples/cost-estimate/README.md) and [Power](../../hybrid/azure-migrate/skytap-power/examples/cost-estimate/README.md). A workload test cannot establish contract prices.
2. **Resolve fixed capacity and shared ownership.** Check supported database sizes, then use the actual node pools, protected servers and existing licenses. Compare the additional demand with spare capacity before adding new hosts or assigning a whole shared service to one starter.
3. **Estimate variable consumption.** Use [monthly usage models](USAGE.md) for Logic Apps, Document Intelligence and Maps, and the protection models below. [Resize a private inventory](SIZING.md) for an existing row or [review a supplemental charge](SUPPLEMENTAL.md) for an omitted item. Keep private measurements and quotes outside the repository. Document the original period, any scaling factor and who owns shared allowances.

## Check eligibility before using a rate

Existing customers can still create [Azure AD B2C P1 tenants](https://learn.microsoft.com/en-us/azure/active-directory-b2c/faq). [Azure Lab Services](https://learn.microsoft.com/en-us/azure/lab-services/retirement-guide) has closed to new customers and retires on June 28, 2027. Microsoft has also stopped accepting new [Purview data governance accounts](https://learn.microsoft.com/en-us/purview/data-governance-get-started). Confirm the subscription and service lifecycle before extrapolating existing usage.

[Azure Attestation](https://azure.microsoft.com/en-us/pricing/details/azure-attestation/) has no service fee. Account for separately billed telemetry and host compute. [Defender for Resource Manager](https://azure.microsoft.com/en-us/pricing/details/defender-for-cloud/) lists a monthly subscription charge. Confirm the active billing model and existing plan coverage before counting an incremental charge.

## Alternatives to the published medium subtotal

These alternatives are independent **replacement subtotals**. Do not add a value in this table to the published amount. All use USD retail rates effective December 13, 2026. Rates are in the [base catalog](../../catalog/cost-rates.csv) and [additional rate file](optional-rates.csv). The [comparison tests](test_evidence.py) recompute the results in [scope checks](scope-checks.csv) before rounding.

| Case | Published USD/month | Alternative USD/month | What changes |
|---|---:|---:|---|
| [Spring Apps Basic](../../compute/azure-spring-apps/examples/cost-estimate/README.md) | 184.62 | 178.77 | 730 hours at $0.234, with 25 hours covered if the entire grant is available. Includes $13.80 logs. |
| [Spring Apps Standard](../../compute/azure-spring-apps-v2/examples/cost-estimate/README.md) | 437.23 | 432.40 | 730 hours at $0.58, with 8 hours 20 minutes covered if the entire grant is available. Includes $13.83 logs and secrets. |
| [Payment HSM](../../security/azure-payment-hsm/examples/cost-estimate/README.md) | 13.80 | 2,055.50 | Move the device and workspace to [East US](https://learn.microsoft.com/en-us/azure/payment-hsm/support-guide). One payShield10K_LMK1_CPS60 costs 730 × $2.80. The same 10 GB log example costs $11.50 there. Confirm enrollment and add networking and redundancy. |
| [Cosmos DB for PostgreSQL](../../database/cosmos-db-postgresql/examples/cost-estimate/README.md) | 13.80 | 1,329.04 | For an eligible existing cluster use [four vCores per node](https://learn.microsoft.com/en-us/azure/cosmos-db/postgresql/resources-compute), 128 GiB on the coordinator and 512 GiB on each of two workers. Add 730 × (4 × $0.110232 + 8 × $0.142875) and 1,152 × $0.138 to logs. Excludes HA, backup and networking. |
| [Cosmos DB for MongoDB](../../database/cosmos-mongodb/examples/cost-estimate/README.md) | 13.80 | 37.16 | Assume one new [manual 400 RU/s allocation](https://learn.microsoft.com/en-us/azure/cosmos-db/concepts-limits) with no free tier. Add 4 × 730 × $0.008 to logs. Confirm throughput mode, actual minimum and sharing before use. Storage and indexes are extra. |

Spring Apps bills [one base group per running service](https://azure.microsoft.com/en-us/pricing/details/spring-apps/). The published amounts assume an exhausted grant. The [50 vCPU-hours and 100 GB-hours](https://techcommunity.microsoft.com/blog/appsonazureblog/price-reduction---azure-spring-apps-does-more-costs-less/3614058) are shared. Do not allocate the full grant to both services on one subscription. Basic and Standard are [closed to new customers and retire March 31, 2028](https://learn.microsoft.com/en-us/azure/spring-apps/basic-standard/retirement-announcement). Obtain separate migration pricing.

## VM backup and recovery

Run [protection.py](protection.py) from the repository root with Python 3.11 or later. Each illustrative command returns **additional charges only**. The public rates exclude discounts, taxes and charges outside the stated scope. There is no Azure connection.

### Full-month Azure VM Backup in East US 2

For the VM component of [Backup and DR](../../devops/backup-disaster-recovery/terraform/), [Recovery Vault](../../devops/backup-recovery-vault/terraform/), [Backup Policy](../../disaster-recovery/backup-policy-vms/terraform/) or [Backup VMs](../../disaster-recovery/backup-vms/terraform/), enter each VM's protected size before compression and encryption. Enter actual **Standard vaulted GB-months** once for the group. Confirm the redundancy meter from the vault bill, including cross-region restore where enabled.

```sh
python scripts/cost-estimates/protection.py backup --vm-gb 50 --vm-gb 501 --redundancy RA-GRS --stored-gb-months 500
```

This example adds **$53.45**. The [Backup pricing bands](https://azure.microsoft.com/en-us/pricing/details/backup/) charge $5 through 50 GB, $10 above 50 through 500 GB and $10 per started 500 GB for larger VMs. The two VMs cost $5 and $20. Standard RA-GRS storage adds 500 × $0.0569. The other supported meters are LRS, ZRS and GRS. Exclude snapshots, archive, partial-month protection, file shares and databases from this calculation.

The [blob backup policy](../../disaster-recovery/backup-vault/terraform/backup-vault.tf) declares 30 days of **operational** retention. [Operational backup](https://learn.microsoft.com/en-us/azure/backup/blob-backup-overview) keeps changes in the source storage account. Check versioning, soft deletion, change feed and restore operations before pricing. Avoid charging for a vaulted copy based only on the vault declaration.

### Site Recovery to Azure

Use for eligible replicated machines in [Backup and DR](../../devops/backup-disaster-recovery/terraform/), [multi-tier recovery](../../devops/site-recovery/terraform/), [regional recovery](../../disaster-recovery/site-recovery/terraform/) and [AVS recovery](../../disaster-recovery/site-recovery-avs/terraform/). Confirm that the replication target uses the VM Replicated to Azure meter. Pass each machine's **original protection start** and last protected day, both inclusive. Use month end for machines that stay protected. Supply each machine once. Re-enrollment and discontinuous histories need billing review.

```sh
python scripts/cost-estimates/protection.py recovery --month 2026-12 --protected 2026-10-01 2026-12-31 --protected 2026-11-15 2026-12-31 --protected 2026-12-01 2026-12-31
```

[Site Recovery](https://azure.microsoft.com/en-us/pricing/details/site-recovery/) exempts the first 31 days per instance. The December example has 31, 16 and zero paid days. Its additional fee is **$37.90** for 47 ÷ 31 × $25. The month controls the day count only. The price remains fixed to the snapshot. Replication storage, cache, network transfer and recovery compute can accrue even during the free period.

## When a pilot would help

The [offline pilots](pilots/README.md) cover agent routing and tokens, replication changes and log ingestion. They also identify when interactive retention might add a charge. Use the documented export formats to replace the synthetic inputs with existing measurements.

The `PilotWhen` column lists 18 conditional tests. A blank means the review identified a better first source. For the 18, first look for equivalent measurements from an existing workload. Compare plausible low and high quantities using the same monthly scope and the same shared allowances. Skip the test if both results support the same budget decision.

If the range changes the decision, pick one representative test, preferably on an existing isolated environment. Start with agent call counts and tokens per conversation, changed bytes per replication day, or billable logs per host. Use synthetic inputs, measure a normal path and a peak or retry path separately, and record the sample size and limitations. Obtain approval and set a spend limit and cleanup plan before creating billable resources. A short run can estimate units per operation. Use business volume or history to project monthly demand.
