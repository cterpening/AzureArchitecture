# Azure Bastion

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Azure Bastion (Basic SKU) providing secure RDP/SSH connectivity to VMs without exposing public IP addresses. Deployed in a dedicated `AzureBastionSubnet` (/26 minimum) with a Standard Public IP, alongside an isolated VM workload subnet protected by an NSG denying inbound internet traffic.

## Source

[Azure Bastion overview](https://learn.microsoft.com/en-us/azure/bastion/bastion-overview)

## Category

`networking`

## Status

`implemented`

## Architecture Overview

```
┌──────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-bastion-dev                                       │
│                                                                       │
│  VNet: vnet-bastion-dev (10.30.0.0/16)                                │
│   ├─ AzureBastionSubnet (10.30.0.0/26)                               │
│   │   └─ Azure Bastion: bas-bastion-dev (Basic SKU)                  │
│   │       └─ Public IP: pip-bastion-bastion-dev (Static Standard)    │
│   │                                                                   │
│   └─ VM Subnet: snet-vm-bastion-dev (10.30.1.0/24)                   │
│       └─ NSG: nsg-vm-bastion-dev (deny internet inbound)             │
│           └─ Target VMs (no public IP required)                       │
└──────────────────────────────────────────────────────────────────────┘
```

## Deployed Resources

| Resource | Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-{workload}-{env}` | All resources container |
| VNet | `vnet-{workload}-{env}` | 10.30.0.0/16 |
| Bastion Subnet | `AzureBastionSubnet` | /26 minimum, fixed name |
| VM Subnet | `snet-vm-{workload}-{env}` | 10.30.1.0/24 |
| VM NSG | `nsg-vm-{workload}-{env}` | Deny internet inbound |
| Public IP | `pip-bastion-{workload}-{env}` | Static Standard |
| Azure Bastion | `bas-{workload}-{env}` | Basic SKU |

## SKU Comparison

| Feature | Basic | Standard | Developer |
|---|---|---|---|
| RDP/SSH | ✅ | ✅ | ✅ |
| Native client (RDP) | ❌ | ✅ | ✅ |
| File upload/download | ❌ | ✅ | ❌ |
| IP-based connection | ❌ | ✅ | ❌ |
| Private-only deployment | ❌ | ✅ | ❌ |
| Cost | ~\$0.19/hr | ~\$0.32/hr | Free (preview) |

## Prerequisites

- Terraform >= 1.3.0 / Azure CLI with Bicep
- Subnet name **must** be exactly `AzureBastionSubnet`
- Minimum subnet size: /26

## Usage

### Terraform

```bash
cd networking/azure-bastion/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

Run this example from the starter folder containing this README.

```bash
az deployment group create \
  --resource-group rg-bastion-dev \
  --template-file bicep/main.bicep \
  --parameters environment=dev workload=bastion
```

## Connecting to VMs

After deployment, connect to any VM in the VNet via Azure Portal:

1. Navigate to the target VM
2. Click **Connect → Bastion**
3. Enter credentials
4. RDP/SSH session opens in browser (no agent required)

For Standard SKU with native client:
```bash
az network bastion rdp --name bas-bastion-dev --resource-group rg-bastion-dev --target-resource-id <vm-id>
```

## Customization

- Upgrade to `Standard` SKU for native client support, file transfer, and IP-based connections
- Use `Developer` SKU for zero-cost dev/test (no Public IP required, single-VNet only)
- Add additional VM subnets by adding more subnet resources to the VNet

## Operational Considerations

- Basic SKU does not support native RDP client — use Standard for CLI-based connection
- Bastion does not log session content by default — enable diagnostic settings for audit
- NSG on `AzureBastionSubnet` is not supported — leave the subnet without an NSG

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $4.68 | $142.35 | $1,708.20 |
| Including example usage | $5.13 | $156.15 | $1,873.80 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Basic: ~\$0.19/hr ≈ ~\$139/month
- Standard: ~\$0.32/hr ≈ ~\$234/month (add \$0.012/connection-hour for extra features)
- Developer SKU: Free (preview, single VNet, limited features)

## Security Considerations

- VMs have no public IPs — access only via Bastion over HTTPS (443) from internet
- NSG on VM subnet blocks all internet inbound traffic
- Bastion sessions are logged via Azure Monitor when diagnostic settings enabled
- Use Conditional Access policies to restrict who can use Bastion

## Known Gaps / Post-Deploy Steps

- Diagnostic settings for Bastion session logging not included — add for audit compliance
- VMs in the VM subnet not included — deploy separately
- Standard SKU features (file transfer, native client) require upgrading `bastion_sku`

## Next Steps

- Add Linux/Windows VM resources in `vm_subnet_id`
- Enable Bastion diagnostic settings for session audit logging
- Upgrade to Standard SKU for production workloads with native client support

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-network-bastionhost 0.10.0](https://registry.terraform.io/modules/Azure/avm-res-network-bastionhost/azurerm/0.10.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/azure-bastion/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/bastion-host 0.8.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/bastion-host/0.8.2/avm/res/network/bastion-host). For fresh deployments, the published Bastion module names the internal IP configuration IpConfAzureBastionSubnet. The original public IP, subnet and output IDs are preserved.

## AVM compatibility

**Bicep.** Fresh deployments use the internal IP configuration name IpConfAzureBastionSubnet. Existing deployments that need the original child name ipconfig must use the original template. Public IP, subnet, scale settings and exports are preserved. [Source 1](https://github.com/Azure/bicep-registry-modules/blob/avm/res/network/bastion-host/0.8.2/avm/res/network/bastion-host/main.bicep)
