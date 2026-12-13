# IoT Solution with IoT Hub

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

A production-ready Terraform implementation of the [Azure IoT Hub reference architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/iot). Implements the full hot/warm/cold data path for device telemetry ingestion, real-time processing, and long-term archival.

The [private upload example](private-upload/README.md) routes files from internet-connected devices through a TLS gateway and Blob private endpoint, then confirms the transfer with IoT Hub.

## Architecture

```
Devices
  │  MQTT / AMQP / HTTP
  ▼
IoT Hub ──────────────────────────────────────────────────────────────►  DPS
  │  Message routing                                                   (zero-touch provision)
  │
  ├─► Event Hubs (telemetry hub)
  │     │
  │     ├─► Stream Analytics ──────────────────────────────────────────►  Cosmos DB (device state)
  │     │         │                                                         (warm path — 30d TTL)
  │     │         ├──────────────────────────────────────────────────────►  Blob Storage (cold path)
  │     │         │                                                         (archive → tiered lifecycle)
  │     │         └──────────────────────────────────────────────────────►  Event Hubs (alerts hub)
  │     │                                                                    │
  │     └─► Azure Functions (cg-functions) ◄──────────────────────────────►  (alert reaction)
  │               │
  │               └──────────────────────────────────────────────────────►  Cosmos DB (device events)
  │                                                                          (warm path — 7d TTL)
  │
  └─► Blob Storage (file upload container)
```

### Data Paths

| Path | Latency | Storage | Use Case |
|------|---------|---------|----------|
| Hot | Seconds | Event Hubs → Functions | Alert reactions, command dispatch |
| Warm | Minutes | Cosmos DB | Latest device state, recent events (7–30 days) |
| Cold | Hours | Blob Storage | Long-term archive, batch analytics (up to 365 days) |

## Resources Deployed

| Resource | Name Pattern | Purpose |
|----------|-------------|---------|
| Resource Group | `rg-{project}-{env}-{suffix}` | Container for all resources |
| IoT Hub | `iot-{project}-{env}-{suffix}` | Device-to-cloud ingestion |
| Device Provisioning Service | `provs-{project}-{env}-{suffix}` | Zero-touch device enrollment |
| Event Hubs Namespace | `evhns-{project}-{env}-{suffix}` | Message fan-out buffer |
| Event Hub (telemetry) | `evh-telemetry` | Device telemetry stream |
| Event Hub (alerts) | `evh-alerts` | Alert events from Stream Analytics |
| Stream Analytics | `asa-{project}-{env}-{suffix}` | Real-time stream processing |
| Storage Account | `st{project}{env}{suffix}` | Cold path archive + file uploads |
| Cosmos DB | `cosmos-{project}-{env}-{suffix}` | Warm path device state and events |
| Function App | `func-{project}-{env}-{suffix}` | Event-driven alert processing |
| App Service Plan | `asp-{project}-{env}-{suffix}` | Functions compute |
| Key Vault | `kv-{project}-{env}-{suffix}` | Secrets management |
| Log Analytics Workspace | `log-{project}-{env}-{suffix}` | Centralized telemetry logs |
| Application Insights | `appi-{project}-{env}-{suffix}` | Function App monitoring |

## Prerequisites

- Azure subscription with Contributor or Owner role
- Terraform >= 1.5
- Azure CLI authenticated (`az login`)

## Deployment

```bash
# 1. Copy example vars
cp terraform/terraform.tfvars.example terraform/terraform.tfvars

# 2. Edit terraform.tfvars with your project name, environment, and region

# 3. Initialize
terraform -chdir=terraform init

# 4. Review plan
terraform -chdir=terraform plan

# 5. Apply
terraform -chdir=terraform apply
```

## Post-Deployment

### Start the Stream Analytics Job

Stream Analytics jobs are created in a stopped state and must be started manually (or via automation):

```bash
az stream-analytics job start \
  --resource-group <rg-name> \
  --job-name <asa-job-name>
```

### Deploy Function Code

```bash
func azure functionapp publish <func-app-name>
```

### Register Devices with DPS

Use the DPS ID scope from Terraform output to configure device firmware:

```bash
terraform -chdir=terraform output dps_id_scope
```

## Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `project_name` | — | Project identifier used in all resource names |
| `environment` | — | `dev`, `staging`, or `prod` |
| `location` | `eastus2` | Azure region |
| `iothub_sku` | `S1` | IoT Hub SKU (F1/B1-3/S1-3; S1 required for twins and C2D) |
| `iothub_capacity` | `1` | IoT Hub capacity units |
| `eventhub_sku` | `Standard` | Event Hubs SKU (Basic/Standard/Premium) |
| `eventhub_message_retention_days` | `1` | Message retention in days |
| `cosmosdb_consistency_level` | `Session` | Cosmos DB consistency level |
| `cosmosdb_throughput` | `400` | Throughput per container (RU/s) |
| `stream_analytics_units` | `1` | Streaming units (1, 3, 6, 12, …) |
| `functions_sku` | `Y1` | Function App SKU (Y1=Consumption, EP1-3=Premium) |
| `log_retention_days` | `30` | Log Analytics retention in days |

## Outputs

| Output | Description |
|--------|-------------|
| `iothub_hostname` | Device connection hostname |
| `dps_id_scope` | DPS ID scope for firmware provisioning |
| `eventhub_namespace_name` | Event Hubs namespace for consumers |
| `cosmosdb_endpoint` | Cosmos DB URI for application clients |
| `function_app_name` | Function App name for code deployment |
| `key_vault_uri` | Key Vault URI for secret references |
| `log_analytics_workspace_id` | Workspace ID for query and dashboards |

## CAF Compliance

- **Naming**: All resources follow CAF abbreviation and naming pattern guidelines
- **Tagging**: All resources tagged with `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`
- **Security**: Key Vault RBAC authorization, purge protection enabled; storage TLS 1.2 minimum; managed identity for Function App (no stored credentials)
- **Monitoring**: Diagnostic settings enabled on all resources; Application Insights; four metric alerts covering device connectivity, stream processing health, and Event Hubs throttling
- **Cost management**: Lifecycle policy tiers blob data (cool at 30d, archive at 90d, delete at 365d); Cosmos DB TTL prevents unbounded growth; Consumption plan for Functions (scales to zero)

## Estimated Cost (East US 2)

| Component | Dev/Month | Prod/Month |
|-----------|-----------|-----------|
| IoT Hub S1 × 1 unit | ~$25 | ~$25–250 |
| Event Hubs Standard × 1 TU | ~$22 | ~$22–220 |
| Stream Analytics × 1 SU | ~$81 | ~$81–810 |
| Cosmos DB 2×400 RU/s | ~$47 | ~$47+ |
| Storage Account | ~$2 | ~$2–20 |
| Functions (Consumption) | ~$0 | ~$0–10 |
| Log Analytics 5 GB/day | ~$15 | ~$15–150 |
| **Estimated Total** | **~$190** | **~$190–1,450** |

Costs scale with device count, message volume, and streaming units.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py industry/iot-hub-architecture/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/devices/iot-hub 0.4.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/devices/iot-hub/0.4.0/avm/res/devices/iot-hub). The starter keeps SAS authentication for devices, modules and IoT Hub services. When omitted, the module selects TLS 1.2, the public endpoint and unrestricted outbound connectivity.

## AVM compatibility

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Devices/IotHubs, Microsoft.StreamAnalytics/streamingjobs.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.72 | $173.92 | $2,087.04 |
| Including example usage | $6.14 | $186.71 | $2,240.50 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
