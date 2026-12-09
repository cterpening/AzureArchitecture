# Azure Resource Graph

Pattern #170 — Centralized resource inventory and querying using Azure Resource Graph KQL.

## Overview

Azure Resource Graph enables fast, at-scale querying of Azure resources using Kusto Query Language (KQL). This pattern stores shared queries in `Microsoft.ResourceGraph/queries` for team reuse.

## Architecture

- **Shared Query** — Saved KQL query for VM inventory
- **Resource Group** — Query storage container

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | `Microsoft.Resources/resourceGroups` | Container |
| Shared Query | `Microsoft.ResourceGraph/queries` | Saved KQL |

## Sample Queries

```kql
# All VMs
Resources | where type =~ 'microsoft.compute/virtualmachines'
  | project name, location, resourceGroup, tags

# Resources missing required tags
Resources | where tags['Environment'] == '' or isnull(tags['Environment'])
  | project name, type, resourceGroup
```

## Usage

### Terraform
```bash
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan
terraform apply
```

### Bicep
```bash
az deployment group create \
  --resource-group rg-resgraph-dev \
  --template-file bicep/main.bicep
```

## References

- [Azure Resource Graph overview](https://learn.microsoft.com/en-us/azure/governance/resource-graph/overview)
- [Starter queries](https://learn.microsoft.com/en-us/azure/governance/resource-graph/samples/starter)

## Terraform diagnostics

The shared Resource Graph query has no resource-scoped log category in the Azure Monitor index. The optional workspace and identity are available for integration. Terraform omits the previously invalid resource-level diagnostic setting. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Removing that resource from configuration plans deletion of its managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

Terraform and Bicep use the documented `2024-04-01` shared-query API. The query still inventories virtual machines across the scopes visible to its reader. [Shared-query resource reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.resourcegraph/2024-04-01/queries)
