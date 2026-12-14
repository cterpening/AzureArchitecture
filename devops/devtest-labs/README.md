# Azure DevTest Labs

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

## Terraform diagnostic export

The service documents subscription Activity Log entries for lab operations. The Azure Monitor indexes do not confirm log or metric export for the exact ARM type `Microsoft.DevTestLab/labs`. The default keeps the workspace and skips the resource-level diagnostic setting. [Service monitoring documentation](https://learn.microsoft.com/azure/devtest-labs/activity-logs) · [Azure resource log index](https://learn.microsoft.com/azure/azure-monitor/reference/logs-index) · [Azure metrics index](https://learn.microsoft.com/azure/azure-monitor/reference/metrics-index)

For an existing Azure DevTest Labs resource, use `az monitor diagnostic-settings categories list --resource <resource-id> -o json`. Review metric export eligibility as well as the returned category names and groups. To enable an export, supply `resource_diagnostic_categories` with the confirmed `log_categories` or `log_groups`, and any confirmed `metrics`. Terraform reads the categories for that exact resource and checks the selection before submitting it. An unavailable API, missing permission, or rejected category requires investigation. [Category discovery](https://learn.microsoft.com/cli/azure/monitor/diagnostic-settings/categories#az-monitor-diagnostic-settings-categories-list)

**Existing Terraform state:** Before the first upgrade plan, inspect `azurerm_monitor_diagnostic_setting.main[0]` in state and the setting in Azure. Supply its current, supported categories to retain the same address. Leaving the new input null plans removal of a previously managed setting. Confirm continued collection before approving any removal. Setting `enable_monitoring=false` still disables all optional Terraform monitoring.

Pattern #254 — Deploy Azure DevTest Labs with cost control policies: max 5 VMs per user and allowed VM sizes.

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container |
| `azurerm_dev_test_lab` | DevTest Lab |
| `azurerm_dev_test_policy` × 2 | Max VM count and allowed VM sizes |

## Notes
- DevTest Labs enables cost-controlled dev/test environments
- Additional policies: auto-shutdown, IP restriction, marketplace images

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/devtest-labs/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/dev-test-lab/lab/policyset/policy 0.1.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/dev-test-lab/lab/policyset/policy/0.1.0/avm/res/dev-test-lab/lab/policyset/policy). The policy module explicitly sends an empty description and fact data for the per-user VM quota. The lab retains its native storage and VM resource-group defaults.

## AVM compatibility

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.DevTestLab/labs.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
