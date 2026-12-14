# Azure Well-Architected Governance

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #246 — Deploy WAF governance infrastructure: Log Analytics workspace (90-day retention), Monitor Action Group, and diagnostic settings for ongoing assessment telemetry.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_log_analytics_workspace` | WAF assessment data (90-day retention) |
| `azurerm_monitor_action_group` | Alert routing for WAF findings |
| `azurerm_monitor_diagnostic_setting` | Metrics export to Log Analytics |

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
| Workload | waf-governance |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- Azure Advisor recommendations stream to Log Analytics via Azure Monitor diagnostics
- Management Group policy assignment (count=0 by default) — set count=1 and provide a real management group ID
- WAF assessment itself is performed via the Azure Advisor WAF tab or `az advisor assessment` CLI
- Extend with Azure Security Center integration and Workbooks for WAF dashboards

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-insights-actiongroup 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-insights-actiongroup/azurerm/0.3.0), [avm-ptn-policyassignment 0.2.2](https://registry.terraform.io/modules/Azure/avm-ptn-policyassignment/azurerm/0.2.2). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py governance/waf-governance/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/insights/action-group 0.8.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/insights/action-group/0.8.0/avm/res/insights/action-group).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
