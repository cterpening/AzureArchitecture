# SAP on Azure

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

The native Terraform starter uses AzureRM 5.16.0. It retains OS disk deletion on VM deletion, leaves force deletion off and enables floating IPs on the ASCS and HANA load-balancing rules. AzureRM 4.81.0 already documented that the former `graceful_shutdown` setting had no effect. [Former provider behavior](https://github.com/hashicorp/terraform-provider-azurerm/blob/v4.81.0/website/docs/guides/features-block.html.markdown#virtual_machine) · [AzureRM 5 Linux VM deletion](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/internal/services/compute/resources/linux_virtual_machine/r_delete.go)

For an existing installation, save the state and lock file, set `ARM_SUBSCRIPTION_ID` and run `terraform init -upgrade` against the existing backend. Review a refreshed plan for VM or disk replacement, HANA disk attachment LUNs, floating IPs and load-balancer probes. The mock plans cover a two-node HA layout and a single-instance system with NetApp volumes. Follow the SAP system's shutdown procedure before a planned VM removal.

**Category:** Industry  
**Status:** Implemented  
**Source:** [SAP on Azure Architecture Guide](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/sap/sap-overview)

The [SUSE SAP automation pilot](suse-automation/) discovers selected Azure guests, verifies read-only installation media and applies pinned SUSE Salt formulas for HANA, NetWeaver and HA.

## Summary

The starter provisions private Azure hosts and storage for SAP Central Services (ASCS/ERS), application servers and HANA across five subnets. Optional internal load balancers serve the Pacemaker clusters, and Azure NetApp Files supplies shared volumes. The product runbooks cover guest installation and the recovery checks for a licensed landscape.

## Architecture Overview

For a six-site, three-subscription deployment with private shared files and regional recovery, see the [SAP whole landscape](landscape/README.md).

The [Windows NetWeaver pilot](netweaver-windows/README.md) places ASCS, application servers and SQL Server on zonal pairs. The [Oracle pilot](oracle-production/README.md) checks document continuity across a Data Guard transition.

For public Fiori HTTPS and source-restricted SAProuter and Cloud Connector traffic, see [SAP internet connectivity](internet-connectivity/README.md).

For a scale-up HANA system with peer-scoped Azure fencing and SUSE Pacemaker configuration, see [fenced scale-up HANA](hana-scale-up/README.md).

For private S/4HANA ingress and a second fenced pair for ENSA2 central services, see [SAP application high availability](application-ha/README.md).

```
┌─────────────────────────────────────────────────────────┐
│                   Virtual Network (10.1.0.0/16)         │
│                                                         │
│  ┌──────────────────────┐  ┌──────────────────────┐    │
│  │  snet-app (10.1.0/24)│  │  snet-db (10.1.1/24) │    │
│  │                      │  │                      │    │
│  │  ASCS VM 0  ─┐       │  │  HANA VM 0  ─┐       │    │
│  │  ASCS VM 1  ─┤ ILB   │  │  HANA VM 1  ─┤ ILB   │    │
│  │  APP VM 0    │(ASCS) │  │              │(HANA) │    │
│  │  APP VM 1    │       │  │              │       │    │
│  │  APP VM N   ─┘       │  │             ─┘       │    │
│  └──────────────────────┘  └──────────────────────┘    │
│                                                         │
│  ┌─────────────┐  ┌──────────────┐  ┌───────────────┐  │
│  │ snet-mgmt   │  │  snet-anf    │  │AzureBastionSub│  │
│  │(10.1.2/24)  │  │(10.1.3/24)   │  │(10.1.4/27)    │  │
│  │             │  │  ANF Volumes │  │  Bastion Host │  │
│  └─────────────┘  └──────────────┘  └───────────────┘  │
└─────────────────────────────────────────────────────────┘
         │                   │
    Key Vault           Log Analytics
```

## Key Design Decisions

- **Proximity Placement Groups**: All three tiers (ASCS, App, HANA) share a single PPG to minimize inter-tier latency.
- **HA Load Balancers**: Standard ILBs with `enable_floating_ip = true` required for Pacemaker/corosync cluster VIPs.
- **SAP Probe Ports**: ASCS probe port = `62100 + instance_number`; HANA probe = `62503` (HSR convention).
- **HANA Disk Layout**: 4 separate managed disks per VM (data/log/shared/backup) for performance isolation.
- **ANF for shared volumes**: Conditional Azure NetApp Files deployment for `/sapmnt`, `/hana/data`, `/hana/log`, `/hana/shared` (recommended for HA).
- **SUSE SLES for SAP 15 SP5**: Default OS image; certified for SAP workloads on Azure.

## Deployed Resources

| Resource | Count | Notes |
|---|---|---|
| Resource Group | 1 | |
| Virtual Network | 1 | 5 subnets |
| NSGs | 3 | app, db, mgmt |
| Proximity Placement Group | 1 | Shared by all tiers |
| ASCS/ERS VMs | 1–2 | 2 when `enable_ha = true` |
| App Server VMs | 1–20 | Configurable via `app_server_count` |
| HANA VMs | 1–2 | 2 when `enable_ha = true` |
| Internal Load Balancers | 0–2 | ASCS + HANA ILBs (HA only) |
| Availability Sets | 3 | ASCS, App, HANA |
| HANA Managed Disks | 4 per VM | data/log/shared/backup |
| ANF Account + Pool + Volumes | conditional | 4 volumes when `enable_anf = true` |
| Azure Bastion | conditional | When `enable_bastion = true` |
| Key Vault | 1 | RBAC-enabled, purge-protected |
| Log Analytics Workspace | 1 | Always deployed |

## Prerequisites

- Azure subscription with sufficient quota for M-series or E-series VMs in the target region
- For production HANA: M-series VMs require quota approval; use `Standard_E16s_v5` for dev/test
- SSH key pair for VM access
- If using ANF: Azure NetApp Files resource provider must be registered

## Usage

```bash
# 1. Copy and fill in the example vars
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
# Edit terraform/terraform.tfvars with your SAP SID, SSH key, etc.

# 2. Initialize
terraform -chdir=terraform init

# 3. Review
terraform -chdir=terraform plan

# 4. Apply
terraform -chdir=terraform apply
```

### Bicep deployment

```bash
az deployment sub create \
  --location eastus2 \
  --template-file bicep/main.bicep \
  --parameters projectName=sap-demo environment=dev sapSid=HN1 \
               adminSshPublicKey="$(cat ~/.ssh/id_rsa.pub)"
```

## Customization

| Variable | Default | Notes |
|---|---|---|
| `enable_ha` | `true` | Set `false` for single-node dev deployments |
| `hana_vm_size` | `Standard_E16s_v5` | Use `Standard_M32s` or larger for production |
| `app_server_count` | `2` | Scale out horizontally |
| `enable_anf` | `false` | Enable for production HA NFS shares |
| `enable_bastion` | `false` | Enable for secure jump access |

## Operational Considerations

- **Pacemaker/STONITH**: The ILB with floating IP provides the VIP; Pacemaker cluster configuration and STONITH fencing are **not** automated by this Terraform and must be done post-deployment.
- **SAP software installation**: This deploys infrastructure only; SAP software installation uses SAP's own installers (SWPM) or Azure Center for SAP Solutions (ACSS).
- **HANA System Replication**: HANA HSR must be configured manually after VM deployment.
- **Backup**: Consider Azure Backup for SAP HANA (Backint agent) in addition to the local backup disk.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $93.48 | $2,843.22 | $34,118.64 |
| Including example usage | $93.93 | $2,857.05 | $34,284.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


| Environment | Estimated Monthly (USD) |
|---|---|
| Dev (single-node, E16s_v5) | ~$800–$1,200 |
| Staging (HA, E16s_v5) | ~$2,000–$3,000 |
| Production (HA, M32s) | ~$8,000–$15,000+ |

*M-series pricing varies significantly by instance size; M32s is a minimum for small HANA deployments.*

## Security Considerations

- All VMs use SSH key authentication only (no passwords)
- Key Vault uses RBAC authorization with deny-by-default network ACLs
- NSGs enforce deny-all inbound with explicit allow rules only
- Managed Identity on all VMs — no shared keys or connection strings
- Bastion provides SSH access without exposing public IPs

## Known Gaps

- Pacemaker/Corosync cluster configuration is not automated
- SAP software and HANA installation require SWPM or ACSS post-deployment
- Azure Monitor for SAP Solutions (AMS) integration not included
- Private DNS zones not configured (add for production)
- Azure Defender for Servers not enabled (add for production)

## Next Steps

- Enable Azure Center for SAP Solutions (ACSS) for integrated SAP lifecycle management
- Configure Pacemaker HA cluster using Azure Fence Agent
- Set up HANA System Replication (HSR) between the two HANA nodes
- Integrate Azure Monitor for SAP Solutions for SAP-aware monitoring
- Add private DNS zones for SAP hostname resolution

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-network-loadbalancer 0.6.1](https://registry.terraform.io/modules/Azure/avm-res-network-loadbalancer/azurerm/0.6.1). SAP HA frontend addresses are read from Azure after the load balancers are created. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py industry/sap-on-azure/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/load-balancer 0.8.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/load-balancer/0.8.0/avm/res/network/load-balancer). The load balancer module preserves the original frontend placement and backend pool identifiers. Probes and load-balancing rules explicitly request the standard service defaults where the original omitted them.
