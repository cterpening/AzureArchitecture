# Azure NetApp Files

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Enterprise-grade, high-performance NFS/SMB file storage hosted on dedicated NetApp hardware via Azure NetApp Files (ANF). Provides sub-millisecond latency at Standard, Premium, or Ultra service levels with protocol support for NFSv3, NFSv4.1, and SMB/CIFS.

An optional [read-only Object REST API and Fabric shortcut](OBJECT_ACCESS.md) makes a populated directory available for analytics. Both infrastructure formats and the Fabric client have local tests.

The [AIX to RHEL case-document migration](aix-case-reader/README.md) provisions a private RHEL reader and a restricted NFS archive, transfers a frozen database index, and reconciles each linked file by SHA-256.

## Source

[Azure NetApp Files documentation](https://learn.microsoft.com/en-us/azure/azure-netapp-files/)

## Category

`storage`

## Status

`implemented`

## Architecture Overview

```
┌────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-netapp-dev                                 │
│                                                                │
│  VNet: vnet-netapp-dev (10.10.0.0/16)                          │
│   └─ Subnet: snet-netapp-netapp-dev (10.10.1.0/24)            │
│       └─ Delegation: Microsoft.Netapp/volumes                  │
│                                                                │
│  ANF Account: anf-netapp-dev                                   │
│   └─ Capacity Pool: pool-netapp-dev (4 TiB, Standard)         │
│       └─ Volume: vol-netapp-dev (100 GiB, NFSv3)              │
└────────────────────────────────────────────────────────────────┘
```

## Deployed Resources

| Resource | Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-{workload}-{env}` | All resources container |
| Virtual Network | `vnet-{workload}-{env}` | 10.10.0.0/16 |
| Delegated Subnet | `snet-netapp-{workload}-{env}` | Microsoft.Netapp/volumes |
| NetApp Account | `anf-{workload}-{env}` | Regional ANF account |
| Capacity Pool | `pool-{workload}-{env}` | 4 TiB Standard |
| Volume | `vol-{workload}-{env}` | 100 GiB NFSv3 |

## Prerequisites

- Azure subscription with ANF resource provider registered: `az provider register --namespace Microsoft.NetApp`
- Sufficient quota for the selected service level and region
- Terraform >= 1.3.0 / Azure CLI with Bicep

## Usage

For Oracle on a Linux VM, native Terraform, Bicep and AVM Bicep can add a same-zone application volume group with independent data, redo, mirrored redo and recovery volumes. The setup includes single-host export rules, an NFS mount checker and an RMAN restore rehearsal. [Oracle database placement and recovery](oracle/README.md)

For SQL Server on Windows, native Terraform, Bicep and AVM Bicep can add separate continuously available SMB data and log volumes to an existing AD-connected ANF pool. The guide covers service identities, share and folder ACLs, and a SQLCMD backup and restore rehearsal. [SQL Server storage and recovery](sql-server/README.md)

To use either database profile with AVM Bicep, copy its example `.bicepparam` next to [the AVM entry point](AVM_Bicep/main.bicep). The example's `using './main.bicep'` then selects the AVM-based NetApp account deployment and the same database volume module.

All four variants support a Windows Teamcenter FMS primary file volume and an encrypted SMB replica in another zone. The workflow covers FSC service access, application-managed check-in and independent named-reference retrieval. [Teamcenter file storage and recovery](teamcenter/README.md)

### Terraform

```bash
cd storage/azure-netapp-files/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

Run this example from the starter folder containing this README.

```bash
az deployment group create \
  --resource-group rg-netapp-dev \
  --template-file bicep/main.bicep \
  --parameters environment=dev workload=netapp
```

## Customization

- Change `service_level` to `Premium` or `Ultra` for higher throughput tiers
- Add `protocols = ["NFSv4.1"]` or `["SMB"]` for alternate protocol support
- Increase `pool_size_tib` (must be ≥ 4 TiB) for larger workloads
- Add snapshot policies via `azurerm_netapp_snapshot_policy` for data protection

## Operational Considerations

- ANF volumes mount over NFS/SMB directly to VMs or AKS pods via the delegated subnet
- Use Azure Monitor ANF metrics (read IOPS, write latency) for performance baselines
- Cross-region replication available via `azurerm_netapp_volume_replication` for DR

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $19.86 | $604.00 | $7,247.95 |
| Including example usage | $20.31 | $617.80 | $7,413.55 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Billed on capacity pool size (provisioned TiB), not consumed volume space
- Standard ≈ \$0.000202/GiB-hour; Premium ≈ \$0.000350/GiB-hour; Ultra ≈ \$0.000700/GiB-hour
- Minimum pool size is 4 TiB — right-size carefully

## Security Considerations

- Subnet delegation restricts the subnet exclusively to NetApp Files traffic
- Apply NSG rules to limit NFS (TCP/UDP 2049) and SMB (TCP 445) to trusted clients only
- Enable encryption at rest (default in Azure) and in transit via NFSv4.1 Kerberos or SMB encryption

## Known Gaps / Post-Deploy Steps

- Snapshot policies and replication not included — add for production workloads
- NSG on the delegated subnet is post-deploy (ANF does not support NSG during provision)
- Active Directory connection needed for SMB/dual-protocol volumes

## Next Steps

- Configure snapshot policies for hourly/daily recovery points
- Enable cross-region replication for disaster recovery
- Integrate ANF metrics into Azure Monitor alerts

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 10 mock plans run locally. The workload uses [avm-res-netapp-netappaccount 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-netapp-netappaccount/azurerm/0.4.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py storage/azure-netapp-files/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/net-app/net-app-account 0.12.5](https://github.com/Azure/bicep-registry-modules/tree/avm/res/net-app/net-app-account/0.12.5/avm/res/net-app/net-app-account).

## SAS Grid

The [SAS Grid profile](sas-grid/README.md) pairs a restricted shared NFS SASDATA volume with worker-local SASWORK and a licensed sort and aggregation pilot.
