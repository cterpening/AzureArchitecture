# Azure pricing validation for all 336 deployments

On December 15, 2026, all **314 partial estimates at four sizes** matched the [independent calculation](INDEPENDENT.md) and local estimator to the cent. The 22 blocked cases retain blank amounts. See the [priced scenarios](../../catalog/cost-scenarios.csv), [coverage by deployment and size](../../catalog/cost-validation.csv) and [outstanding calculator comparisons](BACKLOG.md).

<!-- calculator coverage -->
The [observations](calculator-checks.csv) record **383 matches from 147 deployments** in the [Azure Pricing Calculator](https://azure.microsoft.com/en-us/pricing/calculator/). All matches cover monthly charges. 213 also have an observed annual amount.

Across all sizes, **402 distinct billing configurations** include 383 matches, 14 [differences](calculator-differences.csv) and 5 [retail-only configurations](BACKLOG.md).

The largest absolute monthly difference per configuration is $0.04. Checking annual quotes revealed 4 discrepancies hidden by monthly rounding. The largest annual difference is $0.48.

Of the retail-only configurations, 5 have [documented calculator limitations](calculator-limits.csv). All have been reviewed.

Adding the displayed monthly charges reproduces the published subtotal exactly in 1,050 of 1,098 fully compared cases. The largest rounding difference is $0.04.

Adding the displayed annual charges reproduces the published subtotal exactly in 397 of 397 fully compared cases. The largest rounding difference is $0.00.

Every priced row matches at all four sizes for **231 of 314 deployments**. This includes 168 of 247 broader estimates and 63 of 67 estimates limited to logs or secrets.

| Size | Direct rows | Same inputs | Different | Retail only | Cases with a match | Cases with all priced rows matched |
|---|---:|---:|---:|---:|---:|---:|
| S | 58 | 1,039 | 89 | 10 | 314 of 314 | 231 of 314 |
| M | 258 | 912 | 19 | 7 | 314 of 314 | 289 of 314 |
| L | 67 | 1,103 | 19 | 7 | 314 of 314 | 289 of 314 |
| XL | 67 | 1,103 | 19 | 7 | 314 of 314 | 289 of 314 |
| All sizes | 450 | 4,157 | 146 | 31 | 1,256 of 1,256 | 1,098 of 1,256 |
<!-- end calculator coverage -->

In [coverage by size](../../catalog/cost-validation.csv), `QuotedComponentsMonthUSD` sums the separately displayed calculator charges once per occurrence. `MonthRoundingDeltaUSD` subtracts the published subtotal, which rounds after adding unrounded charges. The corresponding year columns use observed annual amounts only. A blank means at least one comparable quote is missing or differs, or the case is blocked. These sums reconstruct recorded charges, so they can differ from a combined calculator export.

For example, at S the [container starter](../../compute/container-instances/examples/cost-estimate/README.md) has a $20.28 registry, a $34.44 continuous group, a $0.01 job and $0 of logs. The displayed amounts sum to $54.73. The unrounded charges yield $54.72. The tests bound the difference by half a cent per displayed component plus half a cent for the subtotal.

Every priced deployment has at least one direct or identical-input match **in each size**. The public tests check this on every change. A comparison can cover a product, one meter or equivalent billable usage. The same calculator product can supply several comparisons when its itemized charges or billing zone apply to multiple configurations.

The [calculator uses the Azure Retail Prices API](https://learn.microsoft.com/en-us/azure/cost-management-billing/costs/pricing-calculator) for unit prices. A calculator match checks how the selected units, tiers, quantities and allowances combine. It cannot independently confirm the underlying Microsoft rate. Compare a usage export or invoice with the assumed meters and quantities before budgeting.

- **Direct** identifies the inventory rows used in a recorded comparison. A product can combine several rows, such as a SQL license and compute or an endpoint and its data processing.
- **Same inputs** reuses a comparison only for an identical set of nonempty pricing fields in one billing group. This includes the service, region or billing zone, tier, quantities and units. Only addresses, scenario names and notes are ignored. A reused result requires no additional calculator entry.
- **Different** flags the exact inputs in the [discrepancy log](calculator-differences.csv). These rows do not qualify as matches.
- **Retail only** covers rows checked by replay and Azure retail rates without a calculator comparison. A blank amount means the estimate is blocked. Zero means a priced example really costs zero under its assumptions.

All estimates are incomplete. In particular, [67 deployments cover only logs or secrets](../../catalog/cost-blockers.md#logs-or-secrets-only). A match on those lines says nothing about the cost of running the application. Never add deployments or sizes together. They can share resources, dependencies and allowances.

The [input limitations](calculator-limits.csv) explain why some retail-only configurations could not be compared. For example, the [Traffic Manager](https://azure.microsoft.com/en-us/pricing/details/traffic-manager/) calculator quoted two basic Azure health checks at $0.72 a month and $8.64 annually. It offered a fast-interval add-on but no HTTPS control. Both add-ons would cost $2.00 for two endpoints. The [multi-region web app](../../web/multi-region-web-app/examples/cost-estimate/README.md) uses HTTPS with a 30-second interval. Only the $0.72 basic charge counts as a match.

The [Terraform example comparison](EXAMPLES.md) covers 115 input files across 108 deployments. Its 460 scenarios and six additional calculator observations are counted separately.

## Usage and capacity checks

The [ExpressRoute private peering example](EXPRESSROUTE.md) now contributes one fixed circuit charge at every size. The 200 Mbps Standard metered circuit has the same fixed fee in all four commercial zones. Eight calculator observations check that fee and the four outbound rates. Only the Zone 1 fixed charge enters the published configuration count. The [workload review](WORKLOADS.md) keeps alternate scenarios separate.

### Event delivery and storage

The [Event Grid starter](../../integration/azure-event-grid/examples/cost-estimate/README.md) sends messages to a queue. Its storage account has no linked blob container. Replacing the generic Hot blob example with queue writes changes M from $14.57 to **$14.54**.

- In [Event Grid Basic](https://azure.microsoft.com/en-us/pricing/details/event-grid/), enter one million gross operations for M. One publish and one successful delivery per event represent 500,000 events. The first 100,000 operations are free once, leaving nine blocks at $0.06. Multiple topics or domains in the same estimate share the grant.
- In [Queue Storage](https://azure.microsoft.com/en-us/pricing/details/storage/queues/), enter 50 units of 10,000 Class 1 operations at $0.004 per unit for GPv2 LRS. The $0.20 covers small [Put Message](https://learn.microsoft.com/en-us/rest/api/storageservices/put-message) requests that fit the 64 KiB encoded limit. Filtering, retries, reads, deletes and downstream processing require separate usage.
- Adding $13.80 of log ingestion gives $0.54 + $0.20 + $13.80. S, L and XL total $0.14, $99.74 and $270.14. Recheck the grant if other workloads share it.

For [Azure Files](https://learn.microsoft.com/en-us/azure/storage/files/understanding-billing), use HDD Standard, LRS, pay-as-you-go, Transaction Optimized. At $0.06 per GiB plus $0.015 per 10,000 writes, 10 GiB and 10,000 writes cost $0.615 per month. The calculator shows $0.62 monthly and $7.38 annually. Round after summing the unrounded charges.

The [File Sync share](../../storage/azure-file-sync/examples/cost-estimate/README.md) has a [50 GiB quota](https://learn.microsoft.com/en-us/azure/storage/files/modify-file-share). XL costs $3.15 for 50 GiB and 100,000 writes. The previous 100 GiB estimate of $6.15 exceeds the quota, reducing the corrected XL subtotal from $363.35 to **$360.35**. A full share can [stop synchronization](https://learn.microsoft.com/en-us/azure/storage/file-sync/file-sync-scale-targets). The price at that limit assumes writes over the month. Allow headroom for growth. For 1, 2, 8 and 20 registered servers, use 0, 1, 7 and 19 additional servers under one sync service, at $5 each per month. File operations generated by sync depend on actual changes.

### Data Factory

Select [Data Factory V2 Data Pipeline](https://azure.microsoft.com/en-us/pricing/details/data-factory/data-pipeline/) and public Azure Integration Runtime. M can represent 100 six-minute copies using four data integration units (DIUs) plus 900 other billable orchestration events. Round each copy up to whole minutes before calculating DIU-hours. Enter 1 thousand runs and 40 DIU-hours. The calculator charges $1 + $10. With logs, M totals $24.80. The equivalent S, L and XL totals are $2.75, $140.60 and $372.20. The S field retains 0.25 thousand runs after entry and prices them at $0.25 even when its label rounds to zero. Supply execution hours, managed network, self-hosted runtime, Data Flow and extra operation charges when applicable.

### Model eligibility and tokens

Use [Azure OpenAI regional Standard prices](https://azure.microsoft.com/en-us/pricing/details/azure-openai/) and the [actual model and version](../../ai-ml/MODEL_INVENTORY.md) in Terraform. M uses 1,000,000 uncached input tokens and 250,000 output tokens for chat, or 1,000,000 input tokens for embeddings. The calculator matches the scaled quantities at all four sizes.

| Model version | Input USD per 1,000 | Output USD per 1,000 | Unrounded M USD |
|---|---:|---:|---:|
| GPT-4o 2024-11-20 | 0.00275 | 0.011 | 5.50 |
| GPT-4o mini 2024-07-18 | 0.000165 | 0.00066 | 0.33 |
| text-embedding-3-large v1 | 0.000143 | — | 0.143 |

Review the [retirement schedule](https://learn.microsoft.com/en-us/azure/foundry/openai/concepts/model-retirement-schedule) before budgeting. April 14, 2027 applies to the remaining active chat offers above. The [deprecated mini version](https://learn.microsoft.com/en-us/azure/foundry/openai/concepts/model-retirements#lifecycle-stages) requires prior subscription eligibility. The embedding version currently lists February 9, 2028. Annual figures extrapolate today's prices. They cannot guarantee 12 months of model access. The [Assistants API sunset](https://learn.microsoft.com/en-us/azure/foundry/how-to/navigate-from-classic) also affects the Assistants starter.

Two deployments select GPT-5.1 2025-11-13 with regional Standard. Retail checks found Global and Data Zone pay-as-you-go meters but no matching regional rate in East US or East US 2. Leave those tokens unpriced even if the deployment name mentions GPT-4o.

### Flexible database storage

Include storage only when the provisioned amount and rate match. The three [Moodle](../../web/moodle-netapp-files/examples/cost-estimate/README.md), [WordPress AKS](../../web/wordpress-aks/examples/cost-estimate/README.md) and [WordPress App Service](../../web/wordpress-app-service/examples/cost-estimate/README.md) deployments each specify 32 GiB of [MySQL storage](https://azure.microsoft.com/en-us/pricing/details/mysql/flexible-server/) in East US. Each adds $3.68 per month. For [PostgreSQL](https://azure.microsoft.com/en-us/pricing/details/postgresql/flexible-server/) in East US 2, 32,768 MiB is 32 GiB. The [geo-backup starter](../../database/azure-postgresql-geo-redundant/examples/cost-estimate/README.md) has one primary, adding $3.68. The [cache-aside starter](../../database/cache-aside-redis-postgresql/examples/cost-estimate/README.md) also provisions a standby, adding $7.36 for 64 GiB in total. Growth, backup overage and paid I/O still need inputs.

### MySQL without a declared storage size

The [single-server](../../database/mysql-flexible-server/examples/cost-estimate/README.md) and [HA](../../database/mysql-flexible-ha/examples/cost-estimate/README.md) examples omit the storage block. The [provider](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/internal/services/mysql/resources/mysql_flexible_server/r_expand.go) passes no size, and the [ARM schema](https://learn.microsoft.com/en-us/azure/templates/microsoft.dbformysql/2023-12-30/flexibleservers) does not specify a numeric default. For calculator comparisons, zero out storage to isolate compute. B1ms uses one instance at $0.017 per hour. The [pricing table](https://azure.microsoft.com/en-us/pricing/details/mysql/flexible-server/) lists one vCore and 2 GiB despite the calculator label showing two vCores.

The [20 GiB minimum](https://learn.microsoft.com/en-us/azure/mysql/flexible-server/concepts-storage) and 32 GiB are separate planning choices. The [optional East US 2 rates](optional-rates.csv) model LRS at $0.115 or ZRS at $0.23 per GiB-month. Apply the ZRS rate once to the configured size. Check the invoice meter and growth before using these alternatives.

| Configuration | M excluding storage | M with 20 GiB | M with 32 GiB |
|---|---:|---:|---:|
| B1ms with LRS | $26.21 | $28.51 | $29.89 |
| D2ds v4 HA with ZRS | $263.46 | $268.06 | $270.82 |

Both templates select MySQL 8.0.21. The [version policy](https://learn.microsoft.com/en-us/azure/mysql/concepts-version-policy) starts automatic paid Extended Support on February 1, 2027 for servers still running 8.0. Reprice or upgrade before then. The yearly extrapolation excludes that future charge.

### Log alerts without dimension splits

The [monitoring baseline](../../devops/azure-monitor-baseline/terraform/azure-monitor-baseline.tf) and [alert groups](../../devops/monitor-alerts-action-groups/terraform/alerts.tf) each evaluate one log signal every five minutes without splitting the result by dimension. [Azure Monitor pricing](https://azure.microsoft.com/en-us/pricing/details/monitor/) includes the first time series in the rule charge. In East US 2 the calculator shows a $1.50 base charge and restores one extra $0.15 series after the field loses focus. The comparison uses the itemized $1.50. The recorded product total is $1.65. Its $19.80 annual quote includes the extra series, so the comparable annual field stays blank.

### Probe status and load testing

The [DevOps pipeline](../../devops/cicd-pipeline-azure-devops/terraform/monitoring.tf) omits the web test's enable flag. AzureRM 5.16.0 defines [an optional boolean](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/internal/services/applicationinsights/resources/application_insights_standard_web_test/r_schema.go) and [sends the resulting false value on creation](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/internal/services/applicationinsights/resources/application_insights_standard_web_test/r_create.go). M falls from $37.86 to $29.10. Enabling checks in both locations every five minutes would add 17,520 executions × $0.0005. The explicitly enabled three-location health endpoint retains 26,280 executions.

The [current Azure App Testing price page](https://azure.microsoft.com/en-us/pricing/details/load-testing/) lists virtual user hours (VUH) for JMeter. The East US 2 calculator showed $0 at zero usage, $0.15 at one VUH and $15 at 100 VUH. It showed no separate resource charge. The [retail API](https://prices.azure.com/api/retail/prices) still returns a $10 JMeter resource meter. Keep it in the [optional rates](optional-rates.csv) and check the invoice before adding it. The [two examples](scope-checks.csv) now use only billable VUH, reducing M to $29.03 and $28.80 including other services.

S through XL use 25, 100, 400 and 1,000 virtual users, each for one hour on one engine. For other runs apply the per-run minimum based on 10 users per engine and at least 10 minutes. The calculator amounts for load testing alone are $3.75, $15, $60 and $150. Both retail tiers are preserved for usage beyond 10,000 hours.

### Container group minimum

Azure requires [at least 1 vCPU and 1 GB per group](https://learn.microsoft.com/en-us/azure/container-instances/container-instances-container-groups). The one-shot job now requests both. For S through XL, enter 900, 3,600, 14,400 and 36,000 seconds on one Linux group. At M, $0.0405 for CPU plus $0.00445 for memory rounds to $0.04 monthly but $0.54 annually. This changes the [whole starter's](../../compute/container-instances/examples/cost-estimate/README.md) annual amount from $822.67 to $822.70 even though M still shows $68.56. The continuous groups request 1 vCPU and 1.5 GB for 730 hours. [Round the group's total requests](https://azure.microsoft.com/en-us/pricing/details/container-instances/) up to whole vCPUs and tenths of a GB before multiplying by duration.

### Workspace and data lake compatibility

The [MLOps](../../ai-ml/mlops-v2/examples/cost-estimate/README.md), [batch inference](../../ai-ml/aml-batch-inference/examples/cost-estimate/README.md) and [fine-tuning](../../ai-ml/ai-foundry-llm-fine-tuning/examples/cost-estimate/README.md) templates reference hierarchical storage for workspace defaults. Review the [Machine Learning default storage restrictions](https://learn.microsoft.com/en-us/azure/machine-learning/how-to-create-workspace-template) before deployment. If a data lake is required, price a separate supported default account. MLOps and [stream analytics](../../data/real-time-analytics-stream-analytics/examples/cost-estimate/README.md) also request [blob versioning](https://learn.microsoft.com/en-us/azure/storage/blobs/versioning-overview), which does not support hierarchical accounts. The current examples illustrate existing capacity only. The [Fabric example](EXAMPLES.md) adds one 10 GB hierarchical account with its own ARM declaration.

## Calculator differences

### Hierarchical storage rates

For [Data Lake Storage Gen2](https://learn.microsoft.com/en-us/azure/storage/blobs/data-lake-storage-introduction), choose Standard GPv2 block blobs, **hierarchical namespace**, Hot LRS and pay as you go. Set all billable operations and retrieval to zero and disable SFTP. Use the capacity line only. These prices exclude transactions and index charges.

| Region | Retail USD per GB-month | Calculator at 1,000 GB | Retail at 1,000 GB | Calculator at 10 GB per year | Retail at 10 GB per year |
|---|---:|---:|---:|---:|---:|
| [East US 2](https://prices.azure.com/api/retail/prices?$filter=meterId%20eq%20%279b124d0c-f047-4d17-9540-d825e5560b19%27) | 0.0184 | $18.00 | $18.40 | $2.16 | $2.21 |
| [East US](https://prices.azure.com/api/retail/prices?$filter=meterId%20eq%20%276ed87501-e3eb-415f-9db6-b55aeb803db1%27) | 0.0208 | $21.00 | $20.80 | $2.52 | $2.50 |

The live retail meters confirmed both first-band rates on December 14. The calculator amounts are consistent with using three decimal places per GB. At 2.5 and 10 GB the monthly display agrees to the cent, but the annual amounts differ. At 40 and 100 GB both periods differ. All eight configurations remain flagged. Keep the full retail rates, check the applicable price sheet and treat flat namespace storage separately.

### Key Vault operation counts

At 2,500 Key Vault secret operations, the calculator showed $0.03 monthly and $0.36 annually in East US, East US 2 and West US 2. The calculator has a common field for Standard and Premium. In East US 2, 10,000 operations showed $0.03 and 10,001 showed $0.06. These results are consistent with rounding up to whole units of 10,000.

The [Key Vault billing FAQ](https://azure.microsoft.com/en-us/pricing/details/key-vault/) uses actual operation counts even for partial units. The published small example therefore uses 2,500 ÷ 10,000 × $0.03 = **$0.0075 per vault**, displayed as $0.01, or $0.09 annually. Verify the quantity on a usage export before budgeting. Each of the five affected region and tier combinations remains separate in the discrepancy log. The tests fail if the retail arithmetic changes or if a discrepancy is also recorded as a match.

### Container Apps rounding

For [Container Apps jobs](../../compute/azure-container-apps-jobs/examples/cost-estimate/README.md) in East US 2, 7,500 billable vCPU-seconds and 15,000 billable GiB-seconds cost $0.225. The small example rounds to $0.23. The calculator displayed **$0.22 a month and $2.70 a year**. The annual amount agrees with the unrounded calculation. The CPU and memory rows remain flagged together. The other three sizes matched at $0.90, $3.60 and $9.00 monthly.

## High-cost calculator comparisons

The [subtotal test](test_calculator.py) rebuilds selected examples from comparable amounts at all four sizes, except for the small SAP HANA example affected by Key Vault rounding. Compute, disks, AKS management, egress, regional registry replicas and WAN services can share a Terraform address. Numbered inventory IDs keep each independent charge distinct. SQL compute and licensing and other coupled products stay together. The table uses East US 2, public USD pay-as-you-go pricing and 730 hours per month unless stated otherwise.

| Medium example | Matched charges in USD | Calculated USD | Published USD |
|---|---|---:|---:|
| [Azure VMware Solution](../../hybrid/azure-vmware-solution/examples/cost-estimate/README.md) | 3 AV36 VCF BYOL nodes together at 16,093.46 + 13.80 logs | 16,107.26 | 16,107.26 |
| [SAP Oracle production](../../industry/sap-on-azure/oracle-production/examples/cost-estimate/README.md) | 8 × 280.32 D8s v5 + 2 × 1,681.92 E32ds v5 + 2 × 122.88 P30 + 4 × 17.92 P10 + 2 × 235.52 P40 | 6,394.88 | 6,394.88 |
| [Massive-scale Virtual WAN](../../networking/virtual-wan/massive-scale/examples/cost-estimate/README.md) | 4 × 1,203.77 per hub including inspection + 13.80 logs | 4,828.88 | 4,828.88 |
| [DDoS protection](../../networking/ddos-protection/examples/cost-estimate/README.md) | 2,943.55 network plan + 3.65 static public IPv4 + 13.80 logs | 2,961.00 | 2,961.00 |
| [DDoS security example](../../security/azure-ddos-ip-protection/examples/cost-estimate/README.md) | Same network plan + 13.80 logs, no public IP allocation in this inventory | 2,957.35 | 2,957.35 |
| [SAP HANA](../../industry/sap-on-azure/examples/cost-estimate/README.md) | 2 E16s v5 at 1,471.68 together + 840.96 other compute + 494.08 disks + 36.50 load balancers + 13.80 logs + 0.03 secrets | 2,857.05 | 2,857.05 |
| [Azure Container Storage](../../storage/azure-container-storage/examples/cost-estimate/README.md) | 3 L8s v3 at 1,528.62 together + 21.90 egress capacity + 13.80 logs | 1,564.32 | 1,564.32 |
| [Red Hat OpenShift](../../compute/azure-red-hat-openshift/examples/cost-estimate/README.md) | 3 D8s v3 at 840.96 together + 3 D4s v3 at 420.48 together + 368.64 control disks + 13.80 logs, before worker licensing | 1,643.88 | 1,643.88 |
| [Virtual WAN private DNS](../../networking/virtual-wan/private-link-dns/examples/cost-estimate/README.md) | 2 × (1,095.00 secured hub + 362.50 resolver pair and ruleset + 7.30 private endpoint) + 0.54 shared zone and queries | 2,930.14 | 2,930.14 |
| [Multi-CDN content](../../networking/front-door-waf/multi-cdn-content/examples/cost-estimate/README.md) | 113.15 each for P1v3 in East US 2 and West US 2 + 331.00 Front Door + 0.36 Traffic Manager + 13.80 logs | 571.46 | 571.46 |
| [App Service Environment](../../web/azure-app-service-environment/examples/cost-estimate/README.md) | 281.78 Linux I1v2 + 13.80 logs | 295.58 | 295.58 |

- For VMware, select **AV36**. The East US 2 default AV36P showed $17,942.91 for three nodes. Use the monthly figure for the selected SKU because the displayed hourly rate is rounded. [Portable VCF subscriptions](https://learn.microsoft.com/en-us/azure/azure-vmware/portable-vcf-licensing-reference) are extra.
- For Linux App Service in an App Service Environment v3, select **Isolated v2, I1v2**. East US 2 showed $281.78 monthly per instance at 730 hours. Multiplying the rounded $0.39 hourly label by 730 would overstate this charge by $2.92. Standard S1 also varies by region. A single Linux instance showed $69.35 in East US and East US 2 and $58.40 in West US 2.
- For SAP Oracle, use Linux Ubuntu compute and Premium SSD LRS data disks. The P10 match reuses an earlier observation. SAP Oracle and the massive-scale WAN omit OS disks whose sizes are unspecified. SAP HANA includes OS disks and two Standard HDD S30 backup disks. The Linux VM comparison excludes the [SUSE for SAP image fees](https://learn.microsoft.com/en-us/azure/virtual-machines/linux/azure-hybrid-benefit-linux/), SAP licenses and traffic.
- For [Virtual WAN](https://azure.microsoft.com/en-us/pricing/details/virtual-wan/), repeat the same test in East US 2 and West US 2. The $832.20 product with one connection includes a $182.50 hub, two ExpressRoute scale units at $613.20 together and one $36.50 connection. Use the three separate lines in the CSV. Each deployed hub has a second connection, bringing it to $868.70. Add $280.32 for two D4s v5 VMs, $18.25 for one Standard load balancer rule, $32.85 for NAT and $3.65 for IPv4. Zero the default 1,000 GB of load balancer processing to remove $5 of example traffic. Provider circuits remain separate.
- Both DDoS roots declare a [Network Protection plan](https://azure.microsoft.com/en-us/pricing/details/ddos-protection/) with no overage in this comparison. The name of the security example can be misleading. Check for an existing shared tenant plan before pricing another one.
- For private DNS, select **Integrate Azure Firewall** on one Virtual WAN hub in East US 2 and again in West US 2. Each product includes the $182.50 hub and $912.50 Standard firewall. Leave additional routing units and data processing at zero. [DNS Zone 1](https://azure.microsoft.com/en-us/pricing/details/dns/) covers both regions and East US. One inbound endpoint costs $180, one outbound endpoint $180 and one ruleset $2.50. The shared zone with 25,000, 100,000, 400,000 or 1 million queries costs $0.51, $0.54, $0.66 or $0.90. Private Link processing still requires a traffic estimate.

## New partial estimates and exclusions

### SQL storage and licensing

For [General Purpose databases](https://learn.microsoft.com/en-us/azure/azure-sql/database/service-tiers-vcore?view=azuresql#data-and-log-storage), 32 GB of data plus 30% for logs gives 41.6 billable GB when the data limit is omitted. At $0.115 per GB-month, each database adds **$4.784**. The [failover group](../../disaster-recovery/sql-auto-failover/examples/cost-estimate/README.md) assumes two new, [locally redundant](https://learn.microsoft.com/en-us/azure/azure-sql/database/high-availability-sla?view=azuresql-db) databases with that default. Verify each regional allocation. Its two storage charges add $9.568 before rounding.

Selecting the 32 GB limit, 730 hours, two Gen5 vCores, license included and no backup overage in East US 2 and West US 2 gave **$372.97 monthly and $4,475.65 annually per copy**. Each showed $222.24 compute, $145.95 licensing, $3.68 data and $1.10 log storage. The [tests](test_independent_prices.py) reproduce both product amounts before combining the two regions with monitoring. The product observations separate storage from compute and licensing.

[SQL Ledger](../../database/sql-ledger/examples/cost-estimate/README.md) does not declare a licensing choice. Its partial subtotal includes the compute line from the two-vCore East US 2 comparison and separate storage. Confirm eligible licenses or use the license-included amounts below. [Managed Instance](../../database/azure-sql-managed-instance-auto/examples/cost-estimate/README.md) declares BasePrice, which assumes [Azure Hybrid Benefit](https://learn.microsoft.com/en-us/azure/azure-sql/azure-hybrid-benefit?view=azuresql). Its first 32 GB remain included. These are replacement monthly subtotals in USD.

| Billing assumption | S | M | L | XL |
|---|---:|---:|---:|---:|
| SQL Ledger with SQL licensing | 373.09 | 387.24 | 471.44 | 639.85 |
| Managed Instance with SQL licensing | 736.38 | 750.18 | 832.98 | 998.58 |
| Failover with verified secondary standby relief | 599.99 | 613.79 | 696.59 | 862.19 |

[Hyperscale](../../database/sql-hyperscale/examples/cost-estimate/README.md) includes the 10 GB minimum at $0.25 per allocated GB for a new deployment. With 730 hours of compute, the product is $266.68 + $2.50 = $269.18 before monitoring. [Hyperscale pricing](https://learn.microsoft.com/en-us/azure/azure-sql/database/service-tier-hyperscale) excludes separate SQL licensing and log storage fees. Replace the minimum with actual allocated GB as the data grows.

### Shared capacity and usage

The [gaming backend](../../industry/gaming-backend/examples/cost-estimate/README.md) shares one database across four containers. Its maximum is 4,000 RU/s. The [single-write autoscale rule](https://learn.microsoft.com/en-us/azure/cosmos-db/autoscale-faq) bills 1.5 times the standard meter quantity. At the 400 RU/s minimum, 400 ÷ 100 × 1.5 × 730 × $0.008 = **$35.04**. The medium example rises from $1,218.64 after the AKS egress correction to $1,253.68 with the database minimum. If every hour reaches 4,000 RU/s, replace $35.04 with $350.40 for a $1,569.04 subtotal. The calculator confirmed both amounts at constant 10% and 100% utilization respectively. Measure the highest throughput in each hour and add storage and backup separately.

For [serverless Cosmos DB](https://learn.microsoft.com/en-us/azure/cosmos-db/serverless) in East US and East US 2, the small example uses 250,000 RUs and 0.25 GB. The calculator reset the request field to 1 million RUs on leaving the field. Its $0.31 quote at that higher quantity cannot validate the $0.125 retail charge. Both small configurations stay on the worklist. At 10 million RUs and 10 GB, both regions showed $5.00 per month and $60.00 per year.

In East US and East US 2, the Standard Event Hubs calculator showed $21.90 for one throughput unit and $43.80 for two, without ingress or Capture. [Capture](https://learn.microsoft.com/en-us/azure/event-hubs/event-hubs-capture-overview) adds $73 per throughput unit in East US 2. Both the [Kafka](../../data/event-hubs-kafka/examples/cost-estimate/README.md) and [ADLS](../../data/event-hubs-capture/examples/cost-estimate/README.md) examples capture one four-partition hub at 300-second intervals. After the first event, 730 full hours give 4 × 730 × 12 = **35,040 archive windows**. Empty intervals may write files and a size limit can trigger earlier writes. Measure billable storage operations instead of equating files with transactions.

For [Premium Container Registry](https://learn.microsoft.com/en-us/azure/reliability/reliability-container-registry), enter 730/24 days for each registry or replica. The calculator showed $50.69 for a primary and $101.38 with one additional region. Its replica field accepts a count. Selecting each product region checks the extra unit charge only. Confirm the replication route, synchronization transfer and excess storage separately. At $1.6666 per day, three regions cost $152.08 together before logs.

### SignalR daily allowances

For the [SignalR pilot](../../web/signalr-realtime/examples/cost-estimate/README.md), choose one Standard unit for 365/12 days. Enter gross messages before the daily allowance. At 0.5, 2, 8 and 20 million messages a day, the calculator gave **$48.97, $79.39, $261.89 and $626.89** per average month for SignalR alone. The M case costs $952.65 annually. Adding $148.92 for the B1 worker and $165.60 for monitoring gives $1,267.17. Check uneven traffic day by day because quiet days cannot offset excess messages on other days. Network transfer is separate.

### Redis node counts

The [Azure Retail Prices API](https://learn.microsoft.com/en-us/rest/api/cost-management/retail-prices/azure-retail-prices) identifies billing meters with `isPrimaryMeterRegion`. The East US 2 [P1 SKU](https://prices.azure.com/api/retail/prices?$filter=skuId%20eq%20%27DZH318Z0BQGP%2F001P%27%20and%20priceType%20eq%20%27Consumption%27) returns both a nonprimary whole-cache rate of $0.555 an hour and a primary **P1 Cache Instance** rate of $0.277 per node-hour. The [Premium price](https://azure.microsoft.com/en-us/pricing/details/cache/) covers a two-node shard. At 730 hours the calculator confirmed 2 × $0.277 × 730 = **$404.42** monthly and $4,853.04 annually. The old selection overstated each cache by $0.73 a month.

This reduces the medium subtotal for [the Premium cache](../../database/managed-redis/examples/cost-estimate/README.md) from $426.27 to $425.54 and [availability zones](../../reliability/availability-zones/examples/cost-estimate/README.md) from $632.84 to $632.11. The calculator showed $606.63 with one additional replica and $808.84 with two. Two shards with two additional replicas each cost $1,617.68. These are separate checks of the node rate. The templates specify no additional replicas.

Standard C1 still costs $100.74 monthly at two nodes × 730 hours × $0.069. An [Azure Managed Redis](https://azure.microsoft.com/en-us/pricing/details/managed-redis/) Balanced B3 cache with high availability enabled costs $94.90 for two nodes at $0.065. Keep these products separate and check the [Azure Cache for Redis retirement schedule](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/retirement-faq) before planning new deployments.

### IoT Hub and streaming units

Each of five hubs uses one [Standard S1 unit](https://azure.microsoft.com/en-us/pricing/details/iot-hub/) at $25 per month, including up to 400,000 daily messages metered in 4 KB increments. Check [connection rates and identity limits](https://learn.microsoft.com/en-us/azure/iot-hub/iot-hub-devguide-quotas-throttling) separately. For [East US](../../industry/iot-hub-architecture/examples/cost-estimate/README.md) and [East US 2](../../industry/iot-hub-dps/examples/cost-estimate/README.md), turn on Device Provisioning Service and leave Device Update and Device Registry usage at zero. The provisioning comparisons remove the $25 hub charge to avoid counting it twice.

| Size | Provisioning operations in thousands | Provisioning USD | Hub and provisioning USD per month | Hub and provisioning USD per year |
|---|---:|---:|---:|---:|
| S | 2.5 | 0.25 | 25.25 | 303.00 |
| M | 10 | 1.00 | 26.00 | 312.00 |
| L | 40 | 4.00 | 29.00 | 348.00 |
| XL | 100 | 10.00 | 35.00 | 420.00 |

All five Stream Analytics jobs use the [AzureRM Standard default](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/internal/services/streamanalytics/resources/stream_analytics_job/r_schema.go#L165-L173). Choose Standard, **zero IoT Edge devices** and 730 hours. At $0.11 per unit-hour the calculator showed $80.30 for one unit in East US and $240.90 or $481.80 for three or six units in East US 2. [Standard V2 uses a different scale](https://learn.microsoft.com/en-us/azure/stream-analytics/stream-analytics-streaming-unit-consumption). V2 API values of 3, 7 and 10 represent one third, two thirds and one V2 unit. The estimator leaves V2 jobs unpriced until their meter and tier bands are verified.

### Private endpoints and managed clusters

- The [Foundry landing zone](../../ai-ml/basic-foundry-chat/landing-zone/examples/cost-estimate/README.md) uses two East US endpoints under the supplied mock plan. The [Atlas link](../../compute/azure-container-apps-jobs/atlas-private-link/examples/cost-estimate/README.md) uses one East US 2 endpoint. At M each endpoint has $7.30 of capacity and $0.02 for 1 GB in each direction. The respective $14.64 and $7.32 subtotals exclude model usage and the Atlas subscription. Confirm endpoint reuse and region before budgeting.
- [Service Fabric managed](../../compute/service-fabric-managed/examples/cost-estimate/README.md) adds the [default load balancer and public IP](https://learn.microsoft.com/en-us/azure/service-fabric/how-to-managed-cluster-networking#bring-your-own-azure-load-balancer) at $18.25 and $3.65 per month. The [AzureRM 3.117.1 provider](https://github.com/hashicorp/terraform-provider-azurerm/blob/v3.117.1/internal/services/servicefabricmanaged/service_fabric_managed_cluster_resource.go#L993-L1000) defaults each 128 GiB data disk to Standard_LRS. The example allows AzureRM 3.x, so verify the actual disk type. Three S10 disks at $5.888 each add $17.664. With $411.72 for three Windows nodes and $13.80 for monitoring, M rises from $425.52 to **$465.08**. Add OS disks, disk transactions, network processing and outbound transfer separately.
- The [Fleet Manager hub](../../compute/aks-fleet-manager/examples/cost-estimate/README.md) requires a [Standard AKS cluster](https://learn.microsoft.com/en-us/azure/kubernetes-fleet/concepts-choosing-fleet). Its management fee adds $73.00 to $13.80 for logs at M. Confirm the managed node size, disks and network usage separately. A fleet without a hub has no such management fee.

Across [14 deployments](test_aks_egress.py), 17 clusters use the [AKS Standard load balancer egress path](https://learn.microsoft.com/en-us/azure/aks/egress-outboundtype). Each assumes one outbound rule and one [managed public IPv4](https://learn.microsoft.com/en-us/azure/aks/configure-load-balancer-standard), adding $18.25 + $3.65 = **$21.90 per cluster per month** before traffic. Two user-defined routing examples and one NAT gateway example exclude these default charges. Verify the actual node resource group before adding further addresses or load balancers.

The following changes apply to existing partial estimates. The published subtotals already include them.

| Deployment | Previous M USD | Revised M USD | Correction |
|---|---:|---:|---|
| [OpenShift](../../compute/azure-red-hat-openshift/examples/cost-estimate/README.md) | 1,275.24 | 1,643.88 | One P30 per control node, with separate worker costs as described below. |
| [SAP HANA](../../industry/sap-on-azure/examples/cost-estimate/README.md) | 2,820.55 | 2,857.05 | Two [Standard load balancers](https://azure.microsoft.com/en-us/pricing/details/load-balancer/) with active high-availability rules. |
| [SAP NetWeaver](../../industry/sap-on-azure/netweaver-windows/examples/cost-estimate/README.md) | 168.96 | 205.46 | Central and SQL load balancers, each charged once for the first five rules. Custom Windows image licensing remains unresolved. |
| [Private endpoint hub](../../networking/private-endpoint-hub/examples/cost-estimate/README.md) | 386.43 | 392.91 | Twelve private DNS zones and 100,000 queries each, assuming all are within the first 25 zones. |
| [Front Door global](../../networking/front-door-private-link/mission-critical-http/global/examples/cost-estimate/README.md) | 331.00 | 347.88 | Two [monitored Azure endpoints](https://azure.microsoft.com/en-us/pricing/details/traffic-manager/) on the child profile with HTTPS checks, one basic charge on the parent and one East US 2 workspace using the test region. |
| [Multi-CDN content](../../networking/front-door-waf/multi-cdn-content/examples/cost-estimate/README.md) | 571.10 | 571.46 | One basic Traffic Manager charge for the enabled endpoint. |
| [AKS gateway edge](../../networking/front-door-private-link/aks-gateway/edge/examples/cost-estimate/README.md) | 331.00 | 344.80 | The test region places the workspace in East US 2. Both Front Door examples use 10 GB of logs and a 5 GB allowance at M. |
| [CycleCloud Slurm](../../hpc/cyclecloud-slurm/examples/cost-estimate/README.md) | 153.96 | 169.96 | 100 GiB in a [Premium LRS provisioned v1 file share](https://learn.microsoft.com/en-us/azure/storage/files/modify-file-share) at $0.16 per GiB-month. |

[Always Serve](https://learn.microsoft.com/en-us/azure/traffic-manager/traffic-manager-monitoring#always-serve) retains the basic charge. [External endpoints targeting Azure services](https://learn.microsoft.com/en-us/azure/traffic-manager/traffic-manager-endpoint-types#external-endpoints) use the Azure rate. With DNS queries and fast checks set to zero, the calculator showed $0.36 for one Azure endpoint and $0.72 for two. It had no separate HTTPS option. The two active HTTPS probes on the child profile add $1 each in the [retail schedule](../../catalog/cost-rates.csv), so the combined $2.72 remains retail only. Confirm billing for the disabled nested endpoint separately.

## Changes from the all-scenario review

The [change log](scope-checks.csv) compares selected medium subtotals against [the previous revision](https://github.com/cterpening/AzureArchitecture/tree/1dd3c804431e1bda7ecc5836aad7d66de9d6d0f8). The original review added 60 priced rows across 28 deployments. The published values also reflect the later OpenShift and AKS corrections. The charges in the published column already include these changes. Never add a previous supplement to the new subtotal. The alternative column gives a separate subtotal for a different billing assumption.

| Deployment | Previous USD | Published USD | Newly included charges |
|---|---:|---:|---|
| [VMware Solution](../../hybrid/azure-vmware-solution/examples/cost-estimate/README.md) | 13.80 | 16,107.26 | Three AV36 hosts for 730 hours each. Obtain [portable VMware Cloud Foundation licenses](https://learn.microsoft.com/en-us/azure/azure-vmware/portable-vcf-licensing-reference) separately. |
| [Virtual WAN private DNS](../../networking/virtual-wan/private-link-dns/examples/cost-estimate/README.md) | 0.54 | 2,930.14 | The linked two-region example adds one hub, secured hub firewall, resolver pair, ruleset and private endpoint per region. The shared zone and queries count once. |
| [Massive-scale Virtual WAN](../../networking/virtual-wan/massive-scale/examples/cost-estimate/README.md) | 2,011.08 | 4,828.88 | Eight [ExpressRoute scale units and eight connections](https://azure.microsoft.com/en-us/pricing/details/virtual-wan/) plus four [regional load balancers](https://azure.microsoft.com/en-us/pricing/details/load-balancer/). Provider circuits, disks and traffic are extra. |
| [SAP internet connectivity](../../industry/sap-on-azure/internet-connectivity/examples/cost-estimate/README.md) | 266.45 | 476.69 | Two WAF v2 instances reserve 20 capacity units. The public IP was already included. |
| [AKS cross-region recovery](../../disaster-recovery/aks-cross-region/examples/cost-estimate/README.md) | 905.45 | 999.94 | Two AKS egress paths and one West US 2 [Premium registry replica](https://azure.microsoft.com/en-us/pricing/details/container-registry/) at $1.6666 per day. Sync traffic is extra. |
| [Cosmos DB multi-region](../../data/cosmos-db-multi-region/examples/cost-estimate/README.md) | 11.53 | 198.41 | Two dedicated 400 RU/s containers in two writable regions at $0.016 per 100 RU/s-hour. Add storage and transfer. |
| [SQL automatic failover](../../disaster-recovery/sql-auto-failover/examples/cost-estimate/README.md) | 381.99 | 759.74 | The West US 2 partner mirrors two General Purpose vCores, with licensing and default data and log storage on both readable copies. |

The [input review](../../catalog/cost-input-review.csv) records the source and next input for each of the 25 previously blocked deployments and the 79 previously limited to logs or secrets. Fifteen now have capacity charges. The remaining 89 still need usage, a supported configuration or other inputs. In particular, East US 2 is outside the [published Payment HSM region list](https://learn.microsoft.com/en-us/azure/payment-hsm/support-guide), and two vCores per node fall below the [Cosmos DB for PostgreSQL multi-node minimum](https://learn.microsoft.com/en-us/azure/cosmos-db/postgresql/resources-compute).

Nine WAF v2 gateways declare two instances manually or as an autoscale minimum. Both East US and East US 2 showed $262.80 fixed plus 20 × 730 × $0.0144 = $210.24 in [reserved capacity](https://learn.microsoft.com/en-us/azure/application-gateway/understanding-pricing). The subtotal includes **$473.04 per gateway**. For higher usage, add only the capacity above the minimum in each hour.

The [95-case follow-up](EVIDENCE.md) added one Spring Apps base group for each of two eligible existing service examples. The medium subtotals assume 730 hours and a fully consumed shared grant. Basic increased from $13.80 to $184.62 and Standard from $13.83 to $437.23. The [evidence plan](evidence-plan.csv) identifies how to verify the grant and how to obtain inputs for all remaining cases.

### Alternative assumptions and deployment checks

- Review the [grant, region and capacity alternatives](EVIDENCE.md#alternatives-to-the-published-medium-subtotal) for Spring Apps, Payment HSM and both Cosmos DB configurations. The 76 [optional](optional-rates.csv) and [usage](usage-rates.csv) rate records matched separate retail meter and SKU lookups. These records are outside the 293 published rate records.
- The SQL failover group has no [standby designation](https://learn.microsoft.com/en-us/azure/azure-sql/database/standby-replica-how-to-configure?view=azuresql). With verified standby relief, only the secondary license drops out and the partial subtotal becomes $613.79. Verify the assumed data limits and add replication traffic and backup overages.
- The [OpenShift example](../../compute/azure-red-hat-openshift/examples/cost-estimate/README.md) includes VM compute, three [1,024 GiB Premium SSD LRS control disks](https://learn.microsoft.com/en-us/azure/openshift/openshift-service-definitions#block-storage-rwo) and logs at $1,643.88. The [worker license](https://azure.microsoft.com/en-us/pricing/details/openshift/) adds three four-core units × $0.171 × 730 = $374.49, giving **$2,018.37** before the three 128 GiB worker disks, application volumes and networking. Confirm the worker disk tier. Its retail meter has an empty region field, so the license is shown separately from the region-specific catalog.
- The [SAP landscape](../../industry/sap-on-azure/landscape/examples/cost-estimate/README.md) prices a single site at $1,205.00. A six-site deployment requires five more Premium pools, bringing pool capacity to $7,230.01. Price compute, peering and replication separately.
- [Traffic Manager](../../networking/traffic-manager/README.md) cannot register the selected B1 plans as native Web App endpoints. The Linux S1 alternative with HTTPS monitoring costs $144.27 including logs, before DNS. [Deployment stamps](../../reliability/deployment-stamps/examples/cost-estimate/README.md) places both sites in East US 2. [Each profile supports one native Web App per region](https://learn.microsoft.com/en-us/azure/traffic-manager/traffic-manager-endpoint-types#web-apps-as-endpoints). These examples exclude monitoring until eligible endpoints are specified.
- See each deployment check for regional resource group name conflicts and incompatible multi-region settings. These reviews use the supplied architecture inputs. They do not certify deployability.

## Earlier SQL and network corrections

These monthly medium subtotals show the cumulative revisions from the original comparison. Fixed capacity changes carry through all four sizes. The two peering examples also vary with usage.

| Deployment | Previous USD | Revised USD | What changed |
|---|---:|---:|---|
| [SQL Managed Instance](../../database/sql-managed-instance/examples/cost-estimate/README.md) | 461.99 | 750.21 | Added SQL licensing for four vCores and removed the charge for the included 32 GB. |
| [SQL automatic failover](../../disaster-recovery/sql-auto-failover/examples/cost-estimate/README.md) | 236.04 | 759.74 | Included primary licensing, matching secondary compute and licensing, and data and log storage on both copies. |
| [Windows 365](../../compute/azure-virtual-desktop/windows-365/examples/cost-estimate/README.md) | 3.65 | 36.50 | One NAT gateway. |
| [Private AKS gateway cluster](../../networking/front-door-private-link/aks-gateway/cluster/examples/cost-estimate/README.md) | 578.09 | 610.94 | One NAT gateway. |
| [Secure egress](../../networking/nat-gateway-secure-egress/examples/cost-estimate/README.md) | 21.33 | 54.18 | One NAT gateway. |
| [Cross-tenant app](../../networking/private-endpoint-hub/cross-tenant-app/examples/cost-estimate/README.md) | 168.83 | 201.68 | One NAT gateway. |
| [Department routing](../../networking/virtual-wan/department-routing/examples/cost-estimate/README.md) | 196.30 | 409.62 | Two NAT gateways, two Linux appliances, two public IPs and eight peering ends. |
| [Massive-scale Virtual WAN](../../networking/virtual-wan/massive-scale/examples/cost-estimate/README.md) | 1,879.68 | 4,828.88 | Four NAT gateways, gateway scale units, connections and regional load balancers. |
| [Routed appliances](../../networking/azure-route-server/routed-appliances/examples/cost-estimate/README.md) | 140.16 | 147.46 | Two static public IPv4 addresses from the example configuration. |
| [Dual-stack network](../../networking/ipv6-dual-stack/examples/cost-estimate/README.md) | 11.50 | 11.54 | Two peering ends. Optional probe VMs are disabled by default. |

## Reproduce the calculator sample

Select public Microsoft Customer Agreement pricing in USD with no discounts. Use East US 2 unless noted, 730 hours per average month and the M inventory unless a size is specified. Enter one configuration at a time. The figures below isolate **individual monthly charges** within the deployment. Use the recorded storage exclusions for SQL.

| Calculator selection | Catalog USD | Comparable calculator USD |
|---|---:|---:|
| Managed Instance General Purpose Gen5, four vCores, license included, 32 GB | 736.38 | 736.38 |
| SQL Database General Purpose Gen5, two vCores, license included | 368.19 | 368.19 |
| SQL Database Hyperscale Gen5, two vCores, no replicas | 266.68 | 266.68 |
| SQL Database Standard S0, East US | 14.72 | 14.72 |
| API Management Developer, one unit, East US and East US 2 separately | 48.03 each | 48.03 each |
| API Management Consumption, two million operations | 3.50 | 3.50 |
| Cosmos DB serverless, 1 million RUs and 1 GB at M, four times each at L | 0.50 / 2.00 | 0.50 / 2.00 |
| Analytics Logs, 2.5 / 10 / 40 / 100 GB at S / M / L / XL | 0.00 / 13.80 / 96.60 / 262.20 | 0.00 / 13.80 / 96.60 / 262.20 |
| Standard NAT Gateway, one gateway, no processed GB | 32.85 | 32.85 |
| Azure Firewall, one logical unit, Standard / Premium, no processed GB | 912.50 / 1,277.50 | 912.50 / 1,277.50 |
| Search capacity under Foundry IQ, one Standard S1 unit, semantic ranking off | 245.28 | 245.28 |
| Container Registry Basic / Standard, one registry for 30.41666667 days | 5.07 / 20.28 | 5.07 / 20.28 |
| Service Bus Standard, one base charge | 9.81 | 9.81 |
| Event Grid Basic, one million operations with one 100,000-operation allowance | 0.54 | 0.54 |
| Analytics Logs, East US and West US 2, same four sizes | 0.00 / 11.50 / 80.50 / 218.50 | 0.00 / 11.50 / 80.50 / 218.50 |
| NetApp Files, 4 TiB Standard in East US and East US 2, Premium in East US 2 and West US 2 | 604.00 / 1,205.00 | 604.00 / 1,205.00 |
| Regional GPT-4o-1120 in East US and East US 2, GPT-4o mini in East US, 1M uncached input and 250k output tokens | 5.50 / 0.33 | 5.50 / 0.33 |
| Text-Embedding-3-Large, 1M in either East US region, 10M in East US | 0.14 / 1.43 | 0.14 / 1.43 |
| Service Bus Premium, one messaging unit per namespace, East US 2 and West US 2 | 677.08 each | 677.08 each |
| Private Link, one endpoint, 1 GB each way, East US, East US 2 and Central US | 7.32 each | 7.32 each |
| Linux App Service B1 and 10,000 Standard Key Vault operations in either East US region | 12.41 / 0.03 | 12.41 / 0.03 |
| Windows D2s v5 and D8s v5 per VM, license included | 137.24 / 548.96 | 137.24 / 548.96 |
| Linux D2s v5 and D4s v5 per VM | 70.08 / 140.16 | 70.08 / 140.16 |
| Premium SSD LRS P6, P10 and P20, one disk | 9.28 / 17.92 / 66.56 | 9.28 / 17.92 / 66.56 |
| WAF v2 with 20 reserved units in either East US region, Standard public IPv4 in East US 2 | 473.04 / 3.65 | 473.04 / 3.65 |
| Private DNS, one Zone 1 hosted zone with 100,000 queries | 0.54 | 0.54 |
| Sentinel Analytics tier, 10 GB, no trial credit | 47.60 | 47.60 |
| Front Door Premium, North America, 100,000 requests, 10 GB to clients and 1 GB to origin | 331.00 | 331.00 |
| Hot flat namespace block blobs, LRS, 10 GB and 10,000 writes, East US and East US 2 | 0.26 / 0.23 | 0.26 / 0.23 |
| Container Apps active usage in East US with shared grants exhausted | 1.80 | 1.80 |

The calculator displayed $736.48 for Managed Instance including $0.10 in restore storage. The [first 32 GB of instance storage are included](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/frequently-asked-questions-faq?view=azuresql). The earlier 2 GB failover quote of $368.49 isolates compute and licensing by excluding $0.23 of data storage and $0.07 of log storage. The published estimate uses the [32 GB comparison](#sql-storage-and-licensing). Hyperscale displayed $269.18 including $2.50 of storage. Confirm actual storage and backup inputs before budgeting.

For the two explicit [license-included](https://azure.microsoft.com/en-us/pricing/details/azure-sql-database/single/) General Purpose configurations, the license adds $0.099966 per vCore-hour to regional compute. [SQL Ledger](../../database/sql-ledger/examples/cost-estimate/README.md) leaves its license choice open. Confirm that choice before adding a charge. The [NAT Gateway](https://azure.microsoft.com/en-us/pricing/details/azure-nat-gateway/) comparison covers provisioned hours only. Processing, bandwidth and IP addresses require separate checks.

### Combining charges

- For [AKS firewall egress](../../compute/aks-baseline/firewall-egress/examples/cost-estimate/README.md), both ends of the peering are present. In the calculator, one 10 GB transfer within either East US region bills 10 GB outbound and 10 GB inbound, costing $0.20. That gives the same quantities as one inventory end with equal bidirectional traffic. Entering 10 GB in each outbound field represents both transfers, $0.40 together. At S, a 0.25 GB transfer shows $0.01 monthly and $0.06 annually. Two such transfers cost $0.01 monthly together, using the unrounded $0.005 per transfer.
- For the [small Foundry landing zone](../../ai-ml/basic-foundry-chat/landing-zone/examples/cost-estimate/README.md), the calculator shows $7.31 a month and $87.66 a year per endpoint with 0.25 GB processed each way. Two endpoints cost $175.32 a year or $14.61 a month. Adding two rounded monthly prices would overstate the subtotal by a cent.
- The [basic web application](../../web/basic-web-application/examples/cost-estimate/README.md) totals $38.66 for its four M rows. Linux B1 costs $12.41, SQL S0 $14.72, logs $11.50 and Key Vault $0.03. The S0 observation comes from the identical database example.
- Two [Service Bus namespaces](../../integration/azure-service-bus-geo-dr/examples/cost-estimate/README.md) cost $1,354.15 together before logs. Each rounds to $677.08 separately. Similarly, two GPT-4o mini charges of $0.165 total $0.33. The model selectors for mini and embeddings cannot confirm version availability. Do not infer GPT-5.1 rates from another deployment type.
- The [cross-region NetApp example](../../storage/netapp-cross-region/examples/cost-estimate/README.md) includes two pools at $2,410.00 combined before logs. Replication depends on transferred bytes. Private Link processing is distinct from global peering. Price both peering ends when a traffic path and volume are known.
- The calculator offers a request-based control for [Container Apps consumption](https://learn.microsoft.com/en-us/azure/container-apps/billing). To check the job's active meters, use one concurrent request, 60 seconds, one vCPU and 2 GiB. With the full grant, 1,000 executions cost $0. Enter 4,000 to absorb the automatic grant and leave the same billable seconds as 1,000 runs with grants exhausted. The result is $1.44 for CPU and $0.36 for memory. This checks the meters only.

## Reproduce the offline checks

See [automated regression checks](AUTOMATION.md) for the public suite and weekly [live rate audit](RATE_WATCH.md). For full replay, follow the [environment setup](README.md#reproduce-one-inventory). From the repository root, refresh the reports after editing observations, then run the tests.

```sh
python scripts/cost-estimates/calculator_coverage.py
python scripts/cost-estimates/calculator_backlog.py
python scripts/cost-estimates/example_prices.py
python scripts/cost-estimates/run_tests.py
```

The tests use saved observations and local retail schedules. Repeat the manual comparisons when changing pricing inputs or rates. Record the exact sized pricing fields in `Inputs` and, for repeated resources, the chosen address in `Resource`. A change within a free tier must trigger review even if the displayed amount stays the same. The coverage generator refreshes the CSV and the summary table above.

- All 288 [catalog rates](../../catalog/cost-rates.csv) and five [pilot rates](../../web/signalr-realtime/examples/cost-estimate/retail.csv) matched the [Azure Retail Prices API](https://learn.microsoft.com/en-us/rest/api/cost-management/retail-prices/azure-retail-prices) by meter and SKU on December 15 UTC.
- Repricing each of 314 partial deployments at S, M, L and XL reconciled 4,784 inventory rows and 3,768 daily, monthly and yearly amounts. All 22 blocked deployments retained blank amounts. Of the partial deployments, 67 cover only logging or secrets.
- The inventory reader still reports 54 unresolved iteration or count expressions across 36 deployments. Confirm test inputs in 37 deployments before relying on their counts or regions.
- Three published East US 2 Linux VM rates and the [optional DS3 v2 rate](EXAMPLES.md) end on January 31, 2027 at 23:59 UTC. Refresh the [F8s v2 gaming](../../industry/gaming-backend/examples/cost-estimate/README.md), [D11 v2 Data Explorer](../../data/azure-data-explorer/examples/cost-estimate/README.md) and [B2s cross-tenant](../../networking/private-endpoint-hub/cross-tenant-app/examples/cost-estimate/README.md) rates for later usage. Annual figures extrapolate the snapshot.
