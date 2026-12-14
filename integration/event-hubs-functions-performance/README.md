# Event Hubs and Azure Functions - Performance and Scale Architecture

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

This Terraform configuration implements a high-performance, scalable architecture for processing events using Azure Event Hubs and Azure Functions.

## Architecture Overview

This solution demonstrates:
- **Azure Event Hubs**: High-throughput event ingestion
- **Azure Functions**: Serverless event processing with auto-scaling
- **Application Insights**: Monitoring and diagnostics
- **Storage Account**: Function app storage and checkpointing
- **Premium Plan**: Enhanced performance and VNET integration capabilities

## Key Features

- **Auto-scaling**: Functions scale based on Event Hubs partition count
- **Performance optimization**: Premium plan with dedicated compute
- **Monitoring**: Application Insights integration
- **Security**: Managed identities and private endpoints (optional)
- **High availability**: Zone redundancy options

## Prerequisites

- Azure subscription
- Terraform >= 1.3
- Azure CLI installed and authenticated

## Usage

1. Initialize Terraform:
```bash
terraform -chdir=terraform init
```

2. Review the plan:
```bash
terraform -chdir=terraform plan
```

3. Apply the configuration:
```bash
terraform -chdir=terraform apply
```

4. Deploy your function code to the created Function App

## Configuration

Key variables you can customize:
- `location`: Azure region
- `environment`: Environment name (dev, staging, prod)
- `eventhub_partition_count`: Number of partitions (affects scaling)
- `eventhub_message_retention`: Message retention in days
- `function_app_sku`: Function App plan SKU

## Architecture Components

### Event Hubs Namespace
- Standard or Premium tier
- Multiple partitions for parallel processing
- Configurable retention period

### Azure Functions
- Elastic Premium (EP1/EP2/EP3) or Dedicated App Service plan
- Event Hubs trigger binding
- Automatic scaling based on partition count
- Application Insights integration

### Storage Account
- Function app backend storage
- Event Hubs checkpoint storage
- Zone-redundant storage (ZRS) for high availability

## Performance Considerations

1. **Partition Count**: More partitions = more parallel processing
2. **Function Plan**: Premium plans offer better performance and VNET integration
3. **Batch Size**: Configure batch size in function bindings
4. **Prefetch Count**: Optimize Event Hubs consumer settings

## Monitoring

Application Insights provides:
- Function execution metrics
- Event Hubs throughput
- Error tracking and diagnostics
- Performance analytics

## Cost Optimization

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $6.63 | $201.52 | $2,418.20 |
| Including example usage | $7.01 | $213.34 | $2,560.07 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Evaluate a separate Flex Consumption host for variable workloads
- Use Premium plan for consistent high-throughput scenarios
- Configure appropriate retention periods
- Monitor and adjust partition count based on actual load

## Security Best Practices

- Enable managed identities
- Use Azure Key Vault for secrets
- Implement network isolation with private endpoints
- Enable diagnostic logging

## Next Steps

1. Deploy your function code
2. Configure Event Hubs triggers in your functions
3. Set up monitoring alerts
4. Test with sample events
5. Optimize based on performance metrics

## Worker upgrade

The default EP1 host uses .NET 10 isolated. With AzureRM 5, set `ARM_SUBSCRIPTION_ID` for Terraform. An existing `dotnet` input now selects the isolated worker. Port any in-process code and bindings, publish the new worker to a separate host with a dedicated Event Hubs consumer group, then verify checkpointing and downstream effects before switching the production consumer. Keep the old worker available for rollback. Node, Python and Java callers must select a supported version of their own runtime. [Isolated worker migration](https://learn.microsoft.com/en-us/azure/azure-functions/migrate-dotnet-to-isolated-model)

The previous Linux Consumption option supplied no hosting plan. Select Premium or Dedicated here, or use the [Flex Consumption starter](../../compute/functions-flex-consumption/README.md) as a separate deployment. Preserve the old consumer group and checkpoints until cutover.

## Terraform with Azure Verified Modules

After initialization, run the repository-level `python scripts/avm_terraform_plans.py integration/event-hubs-functions-performance/AVM_Terraform` command to inspect properties inside the published module.

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 4 mock plans run locally. The workload uses [avm-res-eventhub-namespace 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-eventhub-namespace/azurerm/0.2.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py integration/event-hubs-functions-performance/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/event-hub/namespace 0.15.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/event-hub/namespace/0.15.3/avm/res/event-hub/namespace). For an unspecified namespace setting the module selects TLS 1.2, requests zone redundancy where Azure supports it, and retains the default public endpoint. The Kafka endpoint follows the namespace tier.
