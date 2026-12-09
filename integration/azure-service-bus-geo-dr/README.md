# Azure Service Bus Geo-DR

Pattern #215 — Azure Service Bus Premium with Geo-Disaster Recovery pairing across two regions.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_servicebus_namespace` (primary) | Premium namespace — East US 2 |
| `azurerm_servicebus_namespace` (secondary) | Premium namespace — West US 2 |
| `azurerm_servicebus_namespace_disaster_recovery_config` | Geo-DR alias |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-servicebus-namespace 0.5.0](https://registry.terraform.io/modules/Azure/avm-res-servicebus-namespace/azurerm/0.5.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

The secondary resource group adds a `-secondary` suffix. Each region needs its own resource group name.
