# Azure Payment HSM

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
terraform init -backend=false
terraform validate
terraform plan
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
