# Azure Functions Durable (Fan-out/Fan-in)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Azure Durable Functions hosting infrastructure — Linux Consumption plan, Function App (Python 3.11), App Insights with workspace-based logging, and storage account. Durable Functions enables stateful orchestration patterns including fan-out/fan-in, chaining, async HTTP polling, and monitoring without managing state yourself.

## Source

[Durable Functions fan-out/fan-in pattern](https://learn.microsoft.com/en-us/azure/azure-functions/durable/durable-functions-cloud-backup)

## Category

`compute`

## Status

`implemented`

## Architecture Overview

```
┌──────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-durfn-dev                                         │
│                                                                       │
│  Function App: func-durfn-dev (Linux Y1 Consumption, Python 3.11)    │
│   ├─ Identity: SystemAssigned                                         │
│   ├─ App Insights: appi-durfn-dev → log-durfn-dev                    │
│   ├─ Storage: stdurfndev (task hub state)                             │
│   └─ Task Hub: DurableFanOutHub                                       │
│                                                                       │
│  Durable Pattern: Fan-out/Fan-in                                      │
│   Orchestrator → N activity functions → aggregate results             │
└──────────────────────────────────────────────────────────────────────┘
```

## Deployed Resources

| Resource | Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-{workload}-{env}` | All resources container |
| Storage Account | `st{workload}{env}` | Task hub state store |
| Log Analytics | `log-{workload}-{env}` | Workspace-based monitoring |
| App Insights | `appi-{workload}-{env}` | Function telemetry |
| Consumption Plan | `plan-{workload}-{env}` | Linux Y1 |
| Function App | `func-{workload}-{env}` | Python 3.11 |

## Prerequisites

- Terraform >= 1.3.0 / Azure CLI with Bicep
- Azure Functions Core Tools v4 for local development
- Python 3.11 for function code

## Usage

### Terraform

```bash
cd compute/functions-durable/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

Run this example from the starter folder containing this README.

```bash
az deployment group create \
  --resource-group rg-durfn-dev \
  --template-file bicep/main.bicep \
  --parameters environment=dev workload=durfn
```

## Fan-out/Fan-in Python Example

```python
# orchestrator.py
import azure.durable_functions as df

def orchestrator_function(context: df.DurableOrchestrationContext):
    # Fan-out: start N parallel activities
    work_items = ["item1", "item2", "item3"]
    tasks = [context.call_activity("ProcessItem", item) for item in work_items]

    # Fan-in: wait for ALL to complete
    results = yield context.task_all(tasks)
    return results

main = df.Orchestrator.create(orchestrator_function)
```

## Customization

- Change `FUNCTIONS_WORKER_RUNTIME` to `dotnet-isolated`, `node`, or `java` for other runtimes
- Upgrade to Premium plan (`EP1`) for VNet integration and no cold starts
- Add `azurerm_role_assignment` to grant Function App identity access to Azure resources
- Change `DURABLE_TASK_HUB_NAME` for multi-tenant isolation

## Operational Considerations

- Task hub state stored in Azure Storage (tables, queues, blobs) — monitor storage costs
- Use App Insights Live Metrics to observe orchestration in real-time
- Orchestration history retained in storage; use `purgeInstanceHistoryBy` to manage growth
- Consumption plan has cold-start latency — use Premium for latency-sensitive orchestrations

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $14.03 | $168.41 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Consumption plan: first 1 million executions/month free; ~\$0.20/million beyond
- Storage: minimal (task hub uses tables/queues/blobs at standard rates)
- App Insights: ~\$2.88/GB ingested (workspace-based)

## Security Considerations

- Function App code deployed via zip deploy or CI/CD — never hardcode secrets in code
- System-assigned identity enables credential-less Azure resource access
- `https_only = true` enforced on Function App
- Storage account uses TLS 1.2 minimum

## Known Gaps / Post-Deploy Steps

- Function code not included — deploy via `func azure functionapp publish` or CI/CD
- RBAC for identity (e.g., Storage Blob Data Contributor) not included — add post-deploy
- VNet integration not included — add `azurerm_app_service_virtual_network_swift_connection`

## Next Steps

- Deploy fan-out/fan-in orchestrator, activity, and client functions
- Add RBAC assignments for Function App identity to backend services
- Configure scaling rules and slot deployments for production

## Document classification

With a trained classifier ID, Service Bus starts a Durable Functions instance for an immutable input blob. Activities submit PDF or TIFF files to Azure Document Intelligence and store validated page ranges, class labels, confidence and review routes in Cosmos DB. [Classification workflow and tests](examples/classification/README.md)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cognitiveservices-account 0.14.0](https://registry.terraform.io/modules/Azure/avm-res-cognitiveservices-account/azurerm/0.14.0), [avm-res-web-serverfarm 2.1.0](https://registry.terraform.io/modules/Azure/avm-res-web-serverfarm/azurerm/2.1.0), [avm-res-web-site 0.25.1](https://registry.terraform.io/modules/Azure/avm-res-web-site/azurerm/0.25.1). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/functions-durable/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/web/site 0.24.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/web/site/0.24.1/avm/res/web/site). For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
