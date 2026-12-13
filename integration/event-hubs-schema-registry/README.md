# Pattern #97 — Event Hubs Schema Registry

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

Deploys an **Azure Event Hubs namespace with Schema Registry** for schema-governed event streaming. Includes two schema groups (Avro with Forward compatibility, JSON with Backward compatibility), a dedicated consumer group for downstream processors, and full observability via Log Analytics.

## Resources Deployed

| Resource | Name Pattern | Purpose |
|---|---|---|
| Resource Group | `rg-<project>-<suffix>` | Logical container |
| Log Analytics Workspace | `log-<project>-<suffix>` | Centralised monitoring |
| Event Hubs Namespace | `evhns-<project>-<suffix>` | Standard tier streaming namespace |
| Event Hub | `events` | 4-partition event hub |
| Schema Group (Avro) | `event-schemas` | Forward-compatible Avro schemas |
| Schema Group (JSON) | `json-schemas` | Backward-compatible JSON schemas |
| Consumer Group | `processor-consumer` | Dedicated consumer for event processors |
| Diagnostic Setting | `diag-evhns-<suffix>` | Log/metric forwarding |

## Prerequisites

- Azure subscription with Contributor access
- Resource provider `Microsoft.EventHub` registered
- Terraform >= 1.3 or Azure CLI / Bicep toolchain

## Usage — Terraform

```hcl
module "schema_registry" {
  source       = "./integration/event-hubs-schema-registry/terraform"
  project_name = "myapp"
  environment  = "prod"
  location     = "eastus"
  owner        = "platform-team"
  cost_center  = "CC-2345"
}
```

```bash
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="project_name=myapp" -var="owner=platform-team" -var="cost_center=CC-2345"
terraform -chdir=terraform apply
```

## Usage — Bicep

```bash
az group create --name rg-myapp-prod --location eastus
az deployment group create \
  --resource-group rg-myapp-prod \
  --template-file bicep/main.bicep \
  --parameters projectName=myapp owner=platform-team costCenter=CC-2345
```

## Variables

| Name | Type | Default | Description |
|---|---|---|---|
| `project_name` | string | — | Project name (max 14, lowercase alphanumeric) |
| `environment` | string | `dev` | Environment (dev/staging/prod) |
| `location` | string | `eastus` | Azure region |
| `log_retention_days` | number | `30` | Log Analytics retention (days) |
| `owner` | string | — | Owner tag value |
| `cost_center` | string | — | Cost centre tag value |
| `tags` | map(string) | `{}` | Additional tags |

## Outputs

| Name | Description |
|---|---|
| `resource_group_name` | Resource group name |
| `eventhub_namespace_name` | Event Hubs namespace name |
| `schema_group_avro_name` | Avro schema group name |
| `schema_group_json_name` | JSON schema group name |
| `log_analytics_workspace_id` | Log Analytics workspace resource ID |

## Schema Compatibility Notes

- **Forward** (Avro group): new schemas are forward-compatible with old readers. Producers can add new fields; consumers built against old schemas can still read new messages.
- **Backward** (JSON group): new schemas are backward-compatible with old writers. Consumers can read messages written by older producers.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.72 | $21.90 | $262.80 |
| Including example usage | $1.17 | $35.70 | $428.40 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


The Standard tier namespace is billed per throughput unit (TU). At 1 TU, throughput is 1 MB/s ingress and 2 MB/s egress. Schema Registry in Standard tier includes schema storage at no additional cost.

## Terraform with Azure Verified Modules

After initialization, run the repository-level `python scripts/avm_terraform_plans.py integration/event-hubs-schema-registry/AVM_Terraform` command to inspect properties inside the published module.

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-eventhub-namespace 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-eventhub-namespace/azurerm/0.2.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py integration/event-hubs-schema-registry/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/event-hub/namespace 0.15.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/event-hub/namespace/0.15.3/avm/res/event-hub/namespace). For an unspecified namespace setting the module selects TLS 1.2, requests zone redundancy where Azure supports it, and retains the default public endpoint. The Kafka endpoint follows the namespace tier.
