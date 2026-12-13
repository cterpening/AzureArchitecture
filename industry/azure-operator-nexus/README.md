# Azure Operator Nexus

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #244 — Deploy Azure Operator Nexus infrastructure components: Network Fabric Controller and Nexus bare-metal cluster for telecommunications workloads.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| ARM template (networkFabricControllers) | Nexus Network Fabric Controller |
| ARM template (NetworkCloud/clusters) | Nexus bare-metal cluster |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## CAF Tags

| Tag | Default |
|---|---|
| Environment | dev |
| Workload | operator-nexus |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- The original Terraform starter deploys its Operator Nexus resources through an ARM template targeting `Microsoft.NetworkCloud` and `Microsoft.ManagedNetworkFabric`.
- Requires quota approval and dedicated bare-metal hardware from Microsoft
- Designed for telco network functions (5G core, RAN, edge computing)
- Custom location must be pre-provisioned for cluster attachment
- Only available in specific regions with on-premises rack delivery

## Terraform diagnostics

Terraform attaches diagnostics to the Network Cloud cluster after its ARM deployment. The hardware rack, fabric and custom-location values must be supplied for live provisioning. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Changing the target resource ID can replace the managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

Run `terraform -chdir=terraform init -backend=false`, `terraform -chdir=terraform validate` and `terraform -chdir=terraform test` locally. The diagnostic mock plans use Terraform CLI 1.11 or newer for plan-time ID overrides.

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.NetworkCloud/clusters.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.NetworkCloud/clusters.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
