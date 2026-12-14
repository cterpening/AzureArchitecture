# Azure Monitor SIEM (Microsoft Sentinel)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

Pattern #251 — Deploy Microsoft Sentinel on a Log Analytics workspace with 90-day retention for cloud-native SIEM and SOAR.

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container |
| `azurerm_log_analytics_workspace` | Sentinel data store (90-day retention) |
| `azurerm_sentinel_log_analytics_workspace_onboarding` | Enables Sentinel on the workspace |

## Notes
- Sentinel is enabled by onboarding a Log Analytics workspace
- Data connectors (Azure AD, Office 365, Azure Activity) added post-deployment
- Analytics rules and playbooks configured through Sentinel portal

Sentinel requires its Log Analytics workspace in both monitoring modes. Setting `enable_monitoring = false` (Terraform) or `enableMonitoring=false` (Bicep) turns off the Sentinel health and audit export. Terraform keeps the existing counted workspace through a moved block. When upgrading, the setting's target changes from onboarding to the workspace's `Microsoft.SecurityInsights/settings/SentinelHealth` extension. Health and audit records appear after a monitored event. [Microsoft Sentinel monitoring](https://learn.microsoft.com/azure/sentinel/enable-monitoring)

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py security/azure-sentinel/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/operations-management/solution 0.3.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/operations-management/solution/0.3.1/avm/res/operations-management/solution).

## AVM compatibility

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.SecurityInsights/onboardingStates, Microsoft.OperationsManagement/solutions.

## Cross-product incident pilot

Collect a permitted Defender XDR case, verify its Sentinel membership and check the assigned and unassigned analyst paths. [Incident comparison](../microsoft-defender-for-cloud/xdr/README.md)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $1.56 | $47.60 | $571.20 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
