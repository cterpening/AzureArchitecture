# Cost estimate for `industry/gaming-backend`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $40.72 | $1,238.68 | $14,864.22 |
| Including example usage | $41.22 | $1,253.68 | $15,044.21 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

**Deployment check.** Use the highest throughput reached in each hour. The four containers share one autoscale database. Do not multiply database throughput by the number of containers. [Review assumptions](../../../../scripts/cost-estimates/scope-checks.csv)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_api_management.main`](../../terraform/api-management.tf) | eastus2 | Capacity · Developer Unit (1 Hour) · 730 × $0.0658 | $1.58 | $48.03 | $576.41 |
| [`azurerm_cosmosdb_account.main`](../../terraform/cosmos-db.tf) | eastus2 | Capacity · 100 RU/s (1/Hour) · 4,380 × $0.008 | $1.15 | $35.04 | $420.48 |
| [`azurerm_eventhub_namespace.main`](../../terraform/event-hubs.tf) | eastus2 | Capacity · Standard Throughput Unit (1 Hour) · 1,460 × $0.03 | $1.44 | $43.80 | $525.60 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/front-door.tf) | Zone 1 | Capacity · Standard Base Fees (1/Month) · 1 × $35.0 | $1.15 | $35.00 | $420.00 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/front-door.tf) | Zone 1 | Example · Standard Requests (10K) · 10 × $0.009 | $0.002959 | $0.09 | $1.08 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/front-door.tf) | Zone 1 | Example · Standard Data Transfer In (1 GB) · 1 × $0.02 | $0.000658 | $0.02 | $0.24 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/front-door.tf) | Zone 1 | Example · Standard Data Transfer Out (1 GB) · 10 × $0.0825 | $0.03 | $0.83 | $9.90 |
| [`azurerm_kubernetes_cluster.main`](../../terraform/game-servers.tf) | eastus2 | Capacity · D2ds v5 (1 Hour) · 1,460 × $0.113 | $5.42 | $164.98 | $1,979.76 |
| [`azurerm_kubernetes_cluster.main`](../../terraform/game-servers.tf) | Global | Capacity · Standard Included LB Rules and Outbound Rules (1 Hour) · 730 × $0.025 | $0.60 | $18.25 | $219.00 |
| [`azurerm_kubernetes_cluster.main`](../../terraform/game-servers.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_kubernetes_cluster_node_pool.game_servers`](../../terraform/game-servers.tf) | eastus2 | Capacity · F8s v2 (1 Hour) · 2,190 × $0.338 | $24.34 | $740.22 | $8,882.64 |
| [`azurerm_key_vault.main`](../../terraform/key-vault.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_redis_cache.main`](../../terraform/redis.tf) | eastus2 | Capacity · C1 Cache Instance (1 Hour) · 1,460 × $0.069 | $3.31 | $100.74 | $1,208.88 |
| [`azurerm_storage_account.assets`](../../terraform/storage.tf) | eastus2 | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0184 | $0.01 | $0.18 | $2.21 |
| [`azurerm_storage_account.assets`](../../terraform/storage.tf) | eastus2 | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |
| [`azurerm_web_pubsub.main`](../../terraform/web-pubsub.tf) | eastus2 | Capacity · Standard Unit (1/Day) · 30.416667 × $1.61 | $1.61 | $48.97 | $587.65 |

## Quantity assumptions

- `azurerm_api_management.main` — Primary API Management capacity at 730 hours per unit.
- `azurerm_cosmosdb_account.main` — Four containers share a 4,000 RU/s maximum. The 400 RU/s minimum for 730 hours uses 1.5 times the standard 100 RU/s meter quantity for single-write autoscale. Hourly peaks can raise monthly throughput costs to $350.40 before storage and backup.
- `azurerm_eventhub_namespace.main` — Standard with 2 throughput units for 730 hours.
- `azurerm_cdn_frontdoor_profile.main` — One monthly Standard fee per profile using Zone 1, counted once.
- `azurerm_cdn_frontdoor_profile.main` — Example per profile in Zone 1 assumes 100,000 requests monthly, 1 GB from edge to origin and 10 GB to clients.
- `azurerm_kubernetes_cluster.main` — Linux compute for 1,460 total instance-hours. AKS default pool at configured capacity. Nodes are separate from cluster management.
- `azurerm_kubernetes_cluster.main` — Assume one AKS-managed Standard regional load balancer with one outbound rule per cluster for 730 egress hours.
- `azurerm_kubernetes_cluster.main` — Assume one AKS-managed Standard static public IPv4 address per cluster for 730 egress hours.
- `azurerm_kubernetes_cluster_node_pool.game_servers` — Linux compute for 2,190 total instance-hours. AKS additional pool at configured capacity. Nodes are separate from cluster management.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_redis_cache.main` — One C1 cache with a primary and one replica per resource. Each node bills 730 hours on the Cache Instance meter.
- `azurerm_storage_account.assets` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.
- `azurerm_web_pubsub.main` — Messaging unit count of 1 for an average month. Capacity only.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Networking_FrontDoor` — `DataTransferInGB`, `DataTransferOutGB`, `Requests10K`
- `Security_KeyVault` — `SecretOperations`
- `Storage_Accounts` — `CapacityGB`, `Transactions10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $40.73 | $1,238.98 | $14,867.82 |
| M (1×) | $41.22 | $1,253.68 | $15,044.21 |
| L (4×) | $44.06 | $1,340.08 | $16,080.97 |
| XL (10×) | $49.74 | $1,512.87 | $18,154.50 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check regional replicas, workspace and self-hosted gateways, and data transfer. [`azurerm_api_management.main`](../../terraform/api-management.tf)
- Replace the floor with actual hourly peaks. Count shared throughput once and add storage, indexes and periodic backup copies above the included allowance. [`azurerm_cosmosdb_account.main`](../../terraform/cosmos-db.tf)
- Measure Event Hubs ingress events, retention overages and any extra scale hours. [`azurerm_eventhub_namespace.main`](../../terraform/event-hubs.tf)
- Check edge zones, cache hits, origin egress and any unbundled WAF or domain fees. [`azurerm_cdn_frontdoor_profile.main`](../../terraform/front-door.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_kubernetes_cluster.main`](../../terraform/game-servers.tf), [`azurerm_kubernetes_cluster_node_pool.game_servers`](../../terraform/game-servers.tf)
- Free AKS control plane assumed. Verify the tier and any paid support. [`azurerm_kubernetes_cluster.main`](../../terraform/game-servers.tf)
- Verify the default outbound load balancer and managed IP in the node resource group. Add processed GB and any extra rules above five, addresses or ingress resources. [`azurerm_kubernetes_cluster.main`](../../terraform/game-servers.tf)
- Check AKS ingress, storage volumes and monitoring usage. [`azurerm_kubernetes_cluster.main`](../../terraform/game-servers.tf)
- Replace the AKS additional pool baseline with actual autoscaled node-hours. [`azurerm_kubernetes_cluster_node_pool.game_servers`](../../terraform/game-servers.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/key-vault.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Check table-specific included retention and add chargeable retained GB-months. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Count chargeable notifications by channel and destination. [`azurerm_monitor_action_group.ops`](../../terraform/monitoring.tf)
- Check monitored time series, evaluation frequency and notifications. [`azurerm_monitor_metric_alert.cosmos_request_units`](../../terraform/monitoring.tf), [`azurerm_monitor_metric_alert.redis_memory`](../../terraform/monitoring.tf)
- Verify clustering, extra replicas, migration timeline and transfer. [`azurerm_redis_cache.main`](../../terraform/redis.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.assets`](../../terraform/storage.tf)
- Add gross messages after fan-out and payload sizing. Check transfer and scaling. [`azurerm_web_pubsub.main`](../../terraform/web-pubsub.tf)
- The saved F8s v2 rate ends at 2027-01-31T23:59:00Z. Refresh it for later usage. The yearly figure assumes the snapshot price for all 12 months.
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
