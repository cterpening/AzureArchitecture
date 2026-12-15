# Turning a partial estimate into a budget

Start with the [comparison](../../catalog/cost-estimates.md) or [gap checklist](../../catalog/cost-blockers.md). Open **one deployment**. Check the region, priced scope, source links, quantities and exclusions on its cost page. If the region or count comes from a test, replace it with the intended release inputs. A deployment that references an existing cluster or database may require only incremental capacity.

1. **Decide what belongs in this estimate.** Record the environment, primary and recovery regions, scale limits, hours running, retention and the owner of each shared resource. Compare Terraform inputs with the approved plan. Include recovery tests and seasonal peaks. Exclude disabled resources.
2. **Collect evidence.** Prefer a representative billing month with a known day count. Use service metrics, logs, invoices and the workload owner's load test. Record the dates, unit, measured quantity and whether each allowance remains available. Separate one-time migration from steady operation. For new workloads, label each guess and identify a measurement that can replace it.
3. **Prepare a private import.** Copy the case's `inventory.csv` outside the repo. Replace example quantities in their original units. Preserve IDs, regions, SKUs and currency unless deliberately changing the deployment. Document measurements in `Notes`. [Replay the import](README.md#reproduce-one-inventory). Review every unmatched meter and warning.
4. **Close each gap.** For an unpriced item, obtain a rate with matching region, tier, unit and effective date. Use the [supplemental CSV](SUPPLEMENTAL.md) for extra charges or negotiated replacements. A blocked case starts here without a replay. Leave unknown rates or quantities blank. Record who will confirm each unresolved item. Use an explicit zero only for confirmed zero usage or cost.
5. **Reconcile.** Compare each meter with the relevant bill or quote. Allocate each shared plan and free allowance once. Check tax, discounts and currency separately. A successful import checks only submitted rows. Keep the estimate partial until the owner has reviewed the exclusions.

For cases with missing workload inputs, consult the [evidence plan](evidence-plan.csv). The [pre-deployment guide](EVIDENCE.md) shows how to use existing measurements, price additional meters and decide whether a small test would change a budget decision.

## Four usage examples

The [scenario CSV](../../catalog/cost-scenarios.csv) gives average daily, monthly and yearly USD subtotals for each size. **M reproduces the original example.** These multipliers are illustrative sensitivity tests. Choose by measured volume, independently of deployment size.

| Example input | S · 0.25× | M · 1× | L · 4× | XL · 10× |
|---|---:|---:|---:|---:|
| Workspace ingestion, GB/month | 2.5 | 10 | 40 | 100 |
| Secret operations per vault/month | 2,500 | 10,000 | 40,000 | 100,000 |
| Manual job runs/month at 60 seconds each | 250 | 1,000 | 4,000 | 10,000 |
| Uncached model input tokens/month | 250,000 | 1,000,000 | 4,000,000 | 10,000,000 |
| Typical example stored data, GB | 2.5 | 10 | 40 | 100 |
| [File Sync](../../storage/azure-file-sync/examples/cost-estimate/README.md) stored GiB, capped at share quota | 2.5 | 10 | 40 | 50 |
| Event Grid Basic operations per topic or domain | 250,000 | 1,000,000 | 4,000,000 | 10,000,000 |
| [Queue destination](../../integration/azure-event-grid/examples/cost-estimate/README.md) successful puts | 125,000 | 500,000 | 2,000,000 | 5,000,000 |
| Azure Data Factory activity runs | 250 | 1,000 | 4,000 | 10,000 |
| Azure Data Factory copy DIU-hours | 10 | 40 | 160 | 400 |
| Example [basic web application](../../web/basic-web-application/examples/cost-estimate/README.md) subtotal/month | $27.14 | $38.66 | $107.75 | $245.93 |

The basic web application keeps its Linux plan and SQL database. Only logs and secret operations vary. Charges follow each meter's pricing tiers, so multiplying the medium dollar amount gives the wrong result. An example below its free allowance can show $0 while the rest of the application remains unpriced.

`UsageRowsScaled` counts rows with variable example inputs. The script changes only [listed fields](sizing.py) with recognized example notes. It rounds active users and registered servers up to whole counts. It keeps provisioned resources, 730-hour continuous container groups, SKU, region and allowance thresholds fixed. Size changes do not add missing meters. A capacity-only case repeats the same subtotal. A blocked case stays blank. Check that proposed volume fits provisioned capacity, especially at peak load. Model a different topology separately if scaling would require extra instances, licenses or a new tier.

For a queue destination, `Starter_QueuePuts` uses individual puts. The model assumes one publish and one successful delivery per event. Review retries, filtering, message size and any reads or deletes separately. For File Sync, XL illustrates the price at the full share limit. Leave room for growth. [See the calculator settings](VALIDATION.md#usage-and-capacity-checks).

For other deployment inputs, compare each [tracked Terraform example](EXAMPLES.md) separately. All annual and daily figures use the unrounded monthly subtotal, multiplied by 12 or by 12/365 respectively.

### Create a sized import

From the repository root, after [installing dependencies](README.md#reproduce-one-inventory), run the following with new private output names. Generate each size from the original inventory before making manual changes. Use `S`, `M`, `L` or `XL`.

```sh
python scripts/cost-estimates/sizing.py web/basic-web-application/examples/cost-estimate/inventory.csv --size L -o ../web-large.csv
python scripts/cost-estimates/replay.py ../web-large.csv ../web-large.xlsx
```

The example above should give **$107.75 per average month** with the December 13, 2026 snapshot. The [SignalR pilot](../../web/signalr-realtime/examples/cost-estimate/README.md) requires its own `--catalog web/signalr-realtime/examples/cost-estimate/retail.csv` on replay. To apply a private quote to a resized replay, follow the [alternate replay instructions](SUPPLEMENTAL.md#replace-a-priced-item) using the date of the rates.

## Network egress

Draw each path from producer to consumer, including replication, backups, updates, retries and cross-region failover. For each hop record source and destination regions, direction, service, route and billing owner. Separate internet delivery, regional peering, Private Link processing, gateway or firewall processing, and edge delivery. An outbound byte counter alone cannot identify the charge.

For each route, use actual outbound byte totals when available. Otherwise estimate **monthly payload GB = deliveries per day × mean delivered bytes × 365 ÷ 12 ÷ 1,000,000,000**. Count every recipient of a broadcast. Use compressed bytes on the wire and add measured protocol overhead. Where a cache serves clients, estimate cache misses separately for the origin leg.

| Size | Deliveries/day | Payload/delivery | GB/average month |
|---|---:|---:|---:|
| S | 25,000 | 100 kB | 76.0 |
| M | 100,000 | 100 kB | 304.2 |
| L | 400,000 | 100 kB | 1,216.7 |
| XL | 1,000,000 | 100 kB | 3,041.7 |

These are **payload examples only**. The scenario CSV never inserts this internet traffic automatically. For example, at M with a 90% hit rate and equal-size responses, the origin sends about 30.4 GB while the edge delivers 304.2 GB. Confirm separate meter coverage before charging both.

- Compare application or gateway metrics with [Cost Management exports](https://learn.microsoft.com/en-us/azure/cost-management-billing/costs/tutorial-improved-exports) by meter, route and region. Check [Azure bandwidth](https://azure.microsoft.com/en-us/pricing/details/bandwidth/), [peering](https://azure.microsoft.com/en-us/pricing/details/virtual-network/) and [Private Link](https://azure.microsoft.com/en-us/pricing/details/private-link/) for applicable tiers. Apply any remaining allowance at its actual billing scope.
- In a peering row, `IngressGB` and `EgressGB` apply to **that end**. Check the opposite end separately. For 50 GB sent from A to B, enter 50 outbound at A and 50 inbound at B. Measure the return path separately. Private Link rows use `PrivateLinkProcessedIngressGB` and `PrivateLinkProcessedEgressGB`. Front Door rows use `DataTransferInGB`, `DataTransferOutGB` and `Requests10K` in the stated billing zone. Keep distinct routes separate.
- Without an applicable import row, use the supplemental file with a unique charge ID per route and rate band. Enter the applicable monthly billable GB, unit price per GB and `Month`. For tiered rates split quantities by band after allowances. If the applicable rate or destination is unknown, leave that amount unresolved.

## Measurement reference

| Cost driver | Where to look and what to enter |
|---|---|
| Application Gateway WAF v2 | Count fixed hours once per gateway. For each hour, use the greater of consumed capacity units and ten times the configured minimum instance count. The published rows already include that minimum. Add excess capacity only once. |
| Premium Container Registry | Count primary registry days in its home region and replication unit days once per additional region. Use 730/24 for a full month. Add regional storage and transfer separately. |
| SQL failover | Each readable General Purpose replica needs regional compute and its own license. Use the partner SKU from the release plan. Remove the secondary license only for a confirmed eligible standby. |
| Cosmos DB multiple writes | Sum dedicated RU/s once per container. Use shared database throughput once when applicable. Divide by 100 and bill the appropriate hourly meter in every region. Check zone uplift, autoscale and replicated storage separately. |
| SQL General Purpose Gen5 | With `LicenseIncluded`, update both the regional compute row and the separate SQL license quantity in vCore-hours. For [Managed Instance](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/frequently-asked-questions-faq?view=azuresql), deduct the included 32 GB per instance before entering billable data storage. Check backup and replica costs separately. Confirm the actual license choice before using Azure Hybrid Benefit. |
| [Standard NAT Gateway](https://azure.microsoft.com/en-us/pricing/details/azure-nat-gateway/) | Use provisioned gateway-hours, independent of the number of linked subnets or IPs. The fixed fee uses a global meter. Add processed GB in both directions, billable transfer and public IPs separately. Check the existing rows for duplicate addresses. |
| VM pools, apps and disaster recovery | From scale history, sum instance count × hours at each level. Split operating systems and sizes. A running standby bills even without requests. Check [Service Fabric](https://azure.microsoft.com/en-us/pricing/details/service-fabric/) node infrastructure, OS and data disks, licensing, backups and load balancing. |
| Shared AKS or database | Compare peak demand with usable spare resources including redundancy and rollout headroom. For example, 6 extra vCPUs against 2 spare requires 4 more usable vCPUs. Confirm memory and placement before selecting nodes. Estimate the incremental node-hours or document how a shared allocation was assigned. |
| Logs and secrets | Sum [billable workspace ingestion](https://learn.microsoft.com/en-us/azure/azure-monitor/logs/analyze-usage) once across connected resources in `IngestedGB`. Check [remaining allowance and retention](https://azure.microsoft.com/en-us/pricing/details/monitor/). Use vault audit counts by operation for `SecretOperations`. Price managed HSMs, keys and certificates separately. |
| Storage and replication | Record average stored GB, changes per day, retained copies, snapshots, reads, writes and restore tests. `Transactions10K` takes 10,000-operation units. `Starter_LakeHotLRS` takes GB. [Elastic SAN](https://azure.microsoft.com/en-us/pricing/details/elastic-san/) base capacity uses GiB, with 1,024 GiB per TiB. A volume carved from that allocation does not create a second base charge. |
| Data pipelines and jobs | From [Data Factory](https://azure.microsoft.com/en-us/pricing/details/data-factory/data-pipeline/) history enter raw activity runs and round each copy duration up to whole minutes before summing hours × data integration units. For [Container Apps](https://azure.microsoft.com/en-us/pricing/details/container-apps/) sum active replica-seconds including retries and multiply by allocated vCPU and GiB separately. Job examples assume subscription grants are exhausted. Verify the plan and grants. |
| Databases and AI | Check [Cosmos DB throughput](https://learn.microsoft.com/en-us/azure/cosmos-db/understand-your-bill) by region, write mode and sharing scope. Enter 400 RU/s as four 100 RU/s blocks per region. For model usage, sum input and output tokens separately by model, version and deployment type. Use raw token counts and review cached tokens separately. |
| Shared networking | Count [DNS resolver](https://azure.microsoft.com/en-us/pricing/details/dns/) endpoints and rulesets by zone. Check [Virtual WAN](https://azure.microsoft.com/en-us/pricing/details/virtual-wan/) hub hours, routing units, gateways, connections and processed GB. For [DDoS protection](https://azure.microsoft.com/en-us/pricing/details/ddos-protection/), confirm whether an existing plan covers the addresses before budgeting another one. |
| Licenses and vendors | Ask the contract owner for edition, billable cores or users, effective dates, inclusions and currency. Record the matching quote reference privately. Confirm that an existing subscription or VM license does not already cover the item. |
