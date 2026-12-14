# Azure Data Explorer

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #226 — Azure Data Explorer (ADX) cluster with telemetry database for high-throughput analytics.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_kusto_cluster` | ADX cluster (Dev No SLA SKU) |
| `azurerm_kusto_database` | Telemetry database (7d hot cache, 30d soft-delete) |

### Ingest device telemetry from IoT Hub

Both native templates can connect an existing IoT Hub in the same subscription to `telemetry-db`. They create a dedicated consumer group on the hub's built-in `events` endpoint, install the table and mapping, and then create the ADX data connection. By default the cluster and database run on their own. This implements the streaming analytics path from Microsoft's architecture. The Cosmos DB operational application and downstream dashboards are separate components. [IoT analytics architecture](https://learn.microsoft.com/azure/architecture/solution-ideas/articles/iot-azure-data-explorer)

For Terraform, set `iot_source` in your tfvars. For Bicep, supply `iotSource` with the matching `hubName`, `resourceGroupName` and `policyName` fields.

```hcl
iot_source = {
  hub_name            = "plant-telemetry"
  resource_group_name = "rg-devices"
  policy_name         = "adx-service"
}
```

Choose an existing hub policy with `ServiceConnect` permission. Supply its name only. This permission includes receiving device-to-cloud messages and sending cloud-to-device messages. The deploying identity needs permission to deploy the consumer group in the hub's resource group and configure the database, script and connection in the cluster's group. If the hub uses custom routes, ensure device telemetry still reaches `events`. Budget for the cluster, IoT Hub traffic and any diagnostic log ingestion. [IoT Hub permissions](https://learn.microsoft.com/azure/iot-hub/authenticate-authorize-sas#access-control-and-permissions) · [ADX data connection and routing](https://learn.microsoft.com/azure/data-explorer/ingest-data-iot-hub-overview)

**Local checks.** Run `terraform -chdir=terraform init -backend=false`, `terraform -chdir=terraform test` and `python iot/verify.py` from this starter directory with Terraform 1.13.5 and Bicep 0.49.2. The checks cover optional resources, the source hub, the dedicated consumer group, database routing, and each mapped field in the sample reading.

**Delivery check.** In a test subscription, wait for the data connection to become active, then send [reading.json](iot/reading.json) as a UTF-8 device-to-cloud message from a registered device. Query `DeviceTelemetry | where EventId == "line-a-0001"` in `telemetry-db` and verify the device, timestamp and temperature. The mapped device ID is the value reported in the message body. For a failure check on the test hub, send a separate malformed body such as `{"eventId":`. The `MULTIJSON` parser rejects a malformed batch, so send the valid sample and confirm its arrival first. With cluster ingestion diagnostics enabled, query `FailedIngestion | where TimeGenerated > ago(1h)` in the destination Log Analytics workspace and match the cluster, database, table and time. Terraform's optional monitoring configures cluster diagnostics. For Bicep, select a diagnostics destination separately. [JSON parser behavior](https://learn.microsoft.com/azure/data-explorer/ingest-json-formats) · [ADX ingestion diagnostics](https://learn.microsoft.com/azure/data-explorer/monitor-data-explorer)

Disabling the Terraform option removes the managed connection, script resource and consumer group. The table and data created by Kusto commands have their own lifecycle. An incremental Bicep deployment that omits the option leaves previously deployed resources in place. To retire that path, remove the connection first and then remove its dedicated consumer group and script after verifying their ownership.

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-kusto-cluster 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-kusto-cluster/azurerm/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/azure-data-explorer/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/kusto/cluster 0.11.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/kusto/cluster/0.11.1/avm/res/kusto/cluster). When unspecified, the cluster uses IPv4, engine V3 and auto-stop when inactive. Optimized autoscale and purge are disabled.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $3.58 | $108.77 | $1,305.24 |
| Including example usage | $4.03 | $122.57 | $1,470.84 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
