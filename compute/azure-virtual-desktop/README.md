# Azure Virtual Desktop Enterprise

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

> **Source**: [Azure Architecture Center — Azure Virtual Desktop for the enterprise](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/wvd/windows-virtual-desktop)
> **Category**: Compute
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

The [Windows 365 Enterprise network connection](windows-365/README.md) deploys a dedicated Cloud PC subnet and an Entra-joined provisioning policy.

The [regional recovery scenario](bcdr/README.md) exercises active-passive host pools and FSLogix Cloud Cache profile recovery.

The [Azure Local RemoteApp scenario](azure-local/README.md) registers an on-premises Windows guest and verifies the pilot user’s application and FSLogix profile.

## Overview

This pattern deploys an enterprise **Azure Virtual Desktop (AVD)** environment — a Host Pool of Windows 11 multi-session session hosts, an Application Group, and a Workspace, with FSLogix profile storage on Azure Files, Key Vault for secrets, and full diagnostic logging.

## Architecture

```
Users (web browser or AVD client)
        │ HTTPS
        ▼
┌───────────────────────────────────────────────────────────────────────┐
│              Azure Virtual Desktop Service (control plane)            │
│  • Workspace: avdws-*                                                 │
│  • App Group: avdag-* (Full Desktop)                                  │
│  • Host Pool: avdhp-* (Pooled, BreadthFirst)                         │
└────────────────────────────┬──────────────────────────────────────────┘
                             │ RDP via AVD gateway (HTTPS/443)
                             ▼
┌───────────────────────────────────────────────────────────────────────┐
│ Resource Group / VNet: 10.20.0.0/16                                   │
│                                                                       │
│  ┌────────────────────────────────────────────────────────────────┐  │
│  │  snet-sessionhosts  10.20.1.0/24                               │  │
│  │                                                                │  │
│  │  vm-avd-01  vm-avd-02  ...  vm-avd-N                          │  │
│  │  Windows 11 25H2 AVD multi-session                             │  │
│  │  Size: Standard_D4s_v4   Premium SSD OS disk                  │  │
│  └────────────────────────────────────────────────────────────────┘  │
│                                                                       │
│  NSG: Allow RDP from WindowsVirtualDesktop service tag only          │
│       Deny direct RDP from internet                                  │
│                                                                       │
│  ┌─────────────────┐  ┌──────────────────────┐  ┌────────────────┐  │
│  │  Azure Files     │  │  Key Vault            │  │  Log Analytics │  │
│  │  FSLogix profiles│  │  Secrets/certs RBAC   │  │  + AVD logs    │  │
│  └─────────────────┘  └──────────────────────┘  └────────────────┘  │
└───────────────────────────────────────────────────────────────────────┘
```

## Resources Deployed

| Resource | Type | Purpose |
|----------|------|---------|
| Host Pool | `azurerm_virtual_desktop_host_pool` | Session host management |
| App Group | `azurerm_virtual_desktop_application_group` | Full desktop delivery |
| Workspace | `azurerm_virtual_desktop_workspace` | User portal |
| Session Host VMs | `azurerm_windows_virtual_machine` | Windows 11 AVD multi-session |
| Network Interfaces | `azurerm_network_interface` | One per session host |
| VNet + Subnet | `azurerm_virtual_network` | Isolated network |
| NSG | `azurerm_network_security_group` | Block direct RDP |
| Storage + Share | `azurerm_storage_account` + share | FSLogix profiles |
| Key Vault | `azurerm_key_vault` | Secrets management |
| Log Analytics | `azurerm_log_analytics_workspace` | AVD diagnostic logs |
| User Identity | `azurerm_user_assigned_identity` | Managed auth |

## CAF Compliance

- **Naming**: `avdhp-`, `avdws-`, `avdag-`, `vm-avd-`, `vnet-`, `kv-`, `log-`
- **Tagging**: 6 mandatory tags including `DataClassification=Confidential`
- **NSG**: Blocks direct RDP; only AVD gateway service tag allowed
- **FSLogix**: Azure Files with AAD Kerberos authentication
- **Monitoring**: Host Pool and Workspace diagnostic logs → Log Analytics

## Prerequisites

- Azure subscription with AVD resource provider registered
- Entra ID (Azure AD) for user authentication
- `az provider register --namespace Microsoft.DesktopVirtualization`

## Deployment — Terraform

```bash
cd compute/azure-virtual-desktop/terraform

cp terraform.tfvars.example terraform.tfvars
# Supply TF_VAR_admin_password from your secret store or an interactive Terraform prompt.

terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

## Deployment — Bicep

Run this example from the starter folder containing this README.

Set the vault resource ID and secret name in the example parameter file before running the command. ARM resolves the administrator password from that Key Vault reference.

```bash
az group create --name rg-avdent-dev --location eastus

az deployment group create \
  --resource-group rg-avdent-dev \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters.example.json
```

## Assigning Users

After deployment, assign users to the App Group:

```bash
az role assignment create \
  --assignee user@domain.com \
  --role "Desktop Virtualization User" \
  --scope <app_group_id_from_outputs>
```

## Configuration

| Variable | Default | Description |
|----------|---------|-------------|
| `host_pool_type` | `Pooled` | `Pooled` (shared) or `Personal` (dedicated) |
| `load_balancer_type` | `BreadthFirst` | `BreadthFirst` (distribute) or `DepthFirst` (fill) |
| `max_sessions_allowed` | `10` | Max concurrent users per VM |
| `session_host_count` | `2` | Number of session host VMs |
| `session_host_size` | `Standard_D4s_v4` | VM size |

## Cost Estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.40 | $12.15 | $145.74 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


| Resource | Approximate Monthly Cost |
|----------|--------------------------|
| 2x Standard_D4s_v4 (8h/day, 22 days) | ~$200 |
| Azure Files (100 GB, LRS) | ~$5 |
| Key Vault | ~$5 |
| Log Analytics | ~$10 |
| **Total** | **~$220 (usage-dependent)** |

## References

- [AVD for the enterprise](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/wvd/windows-virtual-desktop)
- [FSLogix profile containers](https://learn.microsoft.com/en-us/azure/virtual-desktop/fslogix-containers-azure-files)
- [AVD CAF guidance](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/scenarios/wvd/)
- [AVD security baseline](https://learn.microsoft.com/en-us/azure/virtual-desktop/security-guide)

---
*Made with IBM Bob — Azure Architecture Accelerator*

## Terraform credentials

Inject `TF_VAR_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Updating existing session hosts

The session host image is `MicrosoftWindowsDesktop:windows-11:win11-25h2-avd:latest`. Microsoft ended Windows 11 Enterprise multi-session 23H2 servicing on November 10, 2026. Verify the 25H2 image in the deployment region and confirm your applications, policies and profile containers work on a pilot host. Changing the Terraform image reference can replace existing VMs. Add capacity, confirm host registration, use AVD drain mode and wait for sessions to end before retiring the old machines. [Windows servicing calendar](https://learn.microsoft.com/en-us/windows/release-health/supported-versions-windows-client) · [Microsoft image SKU list](https://learn.microsoft.com/en-us/azure/azure-local/manage/virtual-machine-image-azure-marketplace)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-desktopvirtualization-hostpool 0.6.0](https://registry.terraform.io/modules/Azure/avm-res-desktopvirtualization-hostpool/azurerm/0.6.0). The module owns registration-token creation with a 720-hour expiry. To rotate an existing token, use the module lifecycle. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/azure-virtual-desktop/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/desktop-virtualization/host-pool 0.8.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/desktop-virtualization/host-pool/0.8.2/avm/res/desktop-virtualization/host-pool). The AVD module retains the original 30-day token, omits custom RDP settings, and uses the standard agent update policy. It explicitly sends the service defaults for public access, validation, and UDP transport.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Key Vault explicitly uses Azure RBAC for data access. Check the parent storage account ARM ID for each share in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## ArcGIS Pro desktops

Deploy a versioned ArcGIS Pro GPU image, assign desktop users and verify a feature edit through a federated ArcGIS Enterprise service. [ArcGIS Pro profile and acceptance](arcgis/README.md)
