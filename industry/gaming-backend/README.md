# Gaming Backend Services on Azure

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

The cache resource in this starter uses classic Azure Cache for Redis. New customers lost access to Basic, Standard and Premium creation on April 1, 2026. Eligible existing customers can continue during the retirement period through September 30, 2028. For new workloads, evaluate Azure Managed Redis and verify client, cluster, authentication and region compatibility. [Microsoft Redis lifecycle update](https://learn.microsoft.com/en-us/azure/azure-cache-for-redis/cache-whats-new)

A production-ready reference architecture for cloud-native gaming workloads. Provides scalable infrastructure for game server hosting, real-time communication, player data, and global asset delivery.

## Architecture Overview

```
                         ┌─────────────────────────────────────────────┐
                         │           Azure Front Door (CDN)            │
                         │         Global game asset delivery          │
                         └──────────────────┬──────────────────────────┘
                                            │
              ┌─────────────────────────────▼────────────────────────────┐
              │                    API Management                         │
              │          Rate limiting · CORS · Subscription auth         │
              └──────┬──────────────────────┬───────────────────────────┘
                     │                      │
         ┌───────────▼──────────┐  ┌────────▼──────────────┐
         │    AKS Cluster       │  │   Web PubSub Service   │
         │  ┌────────────────┐  │  │  Real-time game events │
         │  │  System Pool   │  │  └────────────────────────┘
         │  │  (D2ds_v5 ×2) │  │
         │  ├────────────────┤  │       ┌──────────────────┐
         │  │  Game Server   │  │       │   Event Hubs     │
         │  │  Pool (F8s_v2) │  │       │  · telemetry     │
         │  │  Autoscale 2–N │  │       │  · matchmaking   │
         │  └────────────────┘  │       │  · audit         │
         └───────────┬──────────┘       └──────────────────┘
                     │
         ┌───────────▼──────────────────────────────────┐
         │                  Data Tier                    │
         │  ┌─────────────┐  ┌──────────────────────┐  │
         │  │  Cosmos DB   │  │   Redis Cache        │  │
         │  │  · players   │  │  Session state       │  │
         │  │  · sessions  │  │  Matchmaking queues  │  │
         │  │  · leaderbd  │  └──────────────────────┘  │
         │  │  · inventory │                             │
         │  └─────────────┘                             │
         │           Storage Account (game assets)      │
         └──────────────────────────────────────────────┘
                     │
         ┌───────────▼──────────────────────────────────┐
         │              Observability & Security         │
         │  Log Analytics  ·  App Insights  ·  Key Vault │
         └───────────────────────────────────────────────┘
```

## Components

| Component | Azure Service | Purpose |
|-----------|--------------|---------|
| Game server compute | AKS (F8s_v2 node pool) | Containerized dedicated game servers |
| Player data | Cosmos DB (SQL API) | Low-latency player profiles, sessions, leaderboard |
| Session cache | Azure Cache for Redis | Sub-millisecond session state and matchmaking queues |
| Telemetry pipeline | Event Hubs | High-throughput ingest of game events and audit logs |
| Real-time broadcast | Azure Web PubSub | Server-push notifications (optional) |
| API gateway | API Management (optional) | Rate limiting, subscriptions, CORS |
| Asset CDN | Azure Front Door (optional) | Global distribution of game client binaries and assets |
| Secret store | Key Vault (RBAC) | All connection strings and credentials |
| Observability | Log Analytics + App Insights | Metrics, logs, alerts |

## Prerequisites

- Azure CLI ≥ 2.55 with the `aks-preview` extension
- Terraform ≥ 1.5
- `kubectl` for post-deployment cluster access
- A container registry (not provisioned here) for game server images

## Deployment

### Terraform

The original starter uses AzureRM 5.16.0. AKS uses manual node provisioning for the system and game-server pools. The vault uses Azure RBAC. The three blob containers use the asset storage account ID, and the three Event Hubs use the namespace ID. Set `ARM_SUBSCRIPTION_ID` to the target Azure subscription before planning. Run `terraform -chdir=terraform test` after initialization for the local mock plans that check these contracts and diagnostic metric categories.

Before deploying game assets, resolve the existing access conflict in [storage.tf](terraform/storage.tf). The asset account disables anonymous blob access, but `game_assets` requests anonymous blob reads. Azure can reject that container setting. To keep the account private, set the container access type to `private` and configure an authenticated path for clients or the CDN origin in [front-door.tf](terraform/front-door.tf). The player-save and telemetry containers are already private.

```bash
cd industry/gaming-backend

cp terraform/terraform.tfvars.example terraform/terraform.tfvars
# Edit terraform/terraform.tfvars with your values

terraform -chdir=terraform init
terraform -chdir=terraform fmt
terraform -chdir=terraform validate
terraform -chdir=terraform plan -out=gaming.tfplan
terraform -chdir=terraform apply gaming.tfplan
```

### Access the AKS cluster

```bash
CLUSTER=$(terraform -chdir=terraform output -raw aks_cluster_name)
RG=$(terraform -chdir=terraform output -raw resource_group_name)

az aks get-credentials --resource-group "$RG" --name "$CLUSTER"
kubectl get nodes
```

### Retrieve secrets from Key Vault

```bash
KV_URI=$(terraform -chdir=terraform output -raw key_vault_uri)

az keyvault secret show --vault-name "${KV_URI##*/}" \
  --name redis-connection-string --query value -o tsv
```

### Bicep

```bash
cd industry/gaming-backend/bicep

az deployment group create \
  --resource-group rg-gamebackend-dev \
  --template-file main.bicep \
  --parameters @main.parameters.json
```

## AKS Game Server Node Pool

Game server pods should use the node selector and toleration below to target the dedicated `gamesvr` node pool:

```yaml
nodeSelector:
  workload-type: game-server

tolerations:
  - key: workload-type
    operator: Equal
    value: game-server
    effect: NoSchedule
```

## Cosmos DB Containers

| Container | Partition Key | Notes |
|-----------|--------------|-------|
| `players` | `/playerId` | Player profiles; autoscale 4 000 RU |
| `game-sessions` | `/sessionId` | Active sessions; TTL 24 h |
| `leaderboard` | `/gameMode` | Composite index on score (desc) |
| `inventory` | `/playerId` | Item ownership |

## Event Hubs

| Hub | Partitions | Retention | Consumer Groups |
|-----|-----------|-----------|----------------|
| `telemetry` | 8 | 3 days | analytics, storage |
| `matchmaking` | 4 | 1 day | — |
| `audit` | 4 | 7 days | — |

Authorization rules:
- `game-servers-send` — Send only (used by game server pods via Key Vault secret)
- `analytics-listen` — Listen only (used by downstream analytics workloads)

## Optional Features

| Feature | Variable | Cost Impact |
|---------|----------|------------|
| Azure Front Door (CDN) | `enable_front_door = true` | ~$35/mo base + data |
| API Management | `enable_api_management = true` | ~$50/mo (Developer SKU) |
| Web PubSub | `enable_web_pubsub = true` | ~$50/mo (Standard S1) |

## Monitoring & Alerts

Pre-configured metric alerts:

| Alert | Threshold | Severity |
|-------|-----------|---------|
| Cosmos DB RU consumption | > 80% normalized RU | 2 (Warning) |
| Redis memory usage | > 85% | 2 (Warning) |

Alert actions are delivered to the `ag-ops-*` action group. Add email/webhook receivers post-deploy:

```bash
az monitor action-group update \
  --resource-group rg-gamebackend-dev \
  --name ag-ops-gamebackend-dev \
  --add-action email ops-email admin@example.com
```

## CAF Alignment

| Dimension | Choice |
|-----------|--------|
| Naming | `{type}-{project}-{env}[-{suffix}]` (CAF abbreviations) |
| Tagging | environment, application, owner, cost_center, managed_by, data_classification |
| Identity | System-assigned managed identity per service; RBAC over access keys |
| Secrets | Key Vault with RBAC authorization; no inline secrets |
| Networking | Dedicated subnets for AKS, data, and APIM tiers |
| Observability | Workspace-based Application Insights; diagnostic settings on all resources |

## Cost Estimate (dev, minimal config)

| Resource | Approx/mo |
|----------|----------|
| AKS (2 × D2ds_v5 + 2 × F8s_v2) | ~$220 |
| Cosmos DB (autoscale, 4 000 RU) | ~$25 |
| Redis Cache (Standard C1) | ~$55 |
| Event Hubs (Standard, 2 TU) | ~$22 |
| Storage Account (LRS) | < $5 |
| Log Analytics + App Insights | ~$10 |
| Key Vault | < $5 |
| **Total (dev, no optional features)** | **~$340/mo** |

Production costs scale primarily with AKS node count, Cosmos RU provisioning, and Event Hubs throughput units.

## Terraform Kubernetes version

Fresh clusters use the AKS recommended version for their region. To keep an explicit version on an existing cluster, set `aks_kubernetes_version` to its supported version and review the plan before upgrading. [AKS version support](https://learn.microsoft.com/en-us/azure/aks/supported-kubernetes-versions)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 4 mock plans run locally. The workload uses [avm-res-signalrservice-webpubsub 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-signalrservice-webpubsub/azure/0.2.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py industry/gaming-backend/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/container-service/managed-cluster 0.15.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/container-service/managed-cluster/0.15.0/avm/res/container-service/managed-cluster). The AKS variant preserves the Free control-plane tier, original public or private access, and the MC_ node resource group naming convention. The module explicitly sends the AKS load balancer timeout of 30 minutes, default storage drivers, and disabled add-ons where the original omitted them.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $38.85 | $1,181.74 | $14,180.94 |
| Including example usage | $39.35 | $1,196.74 | $14,360.93 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
