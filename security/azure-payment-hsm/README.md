# Azure Payment HSM

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #239 — Deploy an Azure Payment HSM (payShield 10K) in a dedicated delegated subnet for PCI-DSS-compliant payment key management.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_virtual_network` | Isolated VNet (10.0.0.0/16) |
| `azurerm_subnet` | Dedicated subnet with HSM delegation |
| ARM template deployment | Payment HSM (payShield10K_LMK1_CPS60) |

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
| Workload | payment-hsm |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Confidential |

## Notes

- Azure Payment HSM requires quota approval and is available in East US and West Europe only
- Subnet must be delegated to `Microsoft.HardwareSecurityModules/dedicatedHSMs`
- SKU `payShield10K_LMK1_CPS60` = Thales payShield 10K with LMK host authentication, 60 CPS
- The HSM resource type is in preview in azurerm 3.x — ARM template used
- PCI-DSS compliant for payment transaction key management (PIN, CVV, EMV)

## Terraform diagnostics

This starter deploys Microsoft.HardwareSecurityModules/dedicatedHSMs. The separately listed paymentHsmClusters log categories apply to a different resource type. Terraform omits the previously invalid resource-level diagnostic setting. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Removing that resource from configuration plans deletion of its managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.HardwareSecurityModules/dedicatedHSMs.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.HardwareSecurityModules/dedicatedHSMs.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
