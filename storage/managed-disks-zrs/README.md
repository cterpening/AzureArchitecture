# Azure Managed Disks ZRS

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #255 — Deploy zone-redundant managed disks (Premium_ZRS) for OS and data volumes that survive availability zone failures.

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container |
| `azurerm_managed_disk` (OS) | 128 GiB Premium_ZRS OS disk |
| `azurerm_managed_disk` (data) | 512 GiB Premium_ZRS data disk |

## Notes
- `Premium_ZRS` replicates synchronously across 3 AZs — survives single zone failure
- ZRS disks are not zone-pinned (no `zone` attribute set)
- Check Premium ZRS availability in the selected region. [Managed disk redundancy](https://learn.microsoft.com/en-us/azure/virtual-machines/disks-redundancy)

## Choose a deployment variant

Each variant provisions an empty 128 GiB disk named `disk-os-zrs-<environment>` and an empty 512 GiB disk named `disk-data-zrs-<environment>`. Both use `Premium_ZRS` with no zone assignment. The OS disk is a blank volume. The starter does not install an operating system or attach a VM.

| Variant | Run from | Scope and local verification |
| --- | --- | --- |
| Original Terraform | [terraform/](terraform/) | Creates its resource group and includes an optional workspace and identity. The repository audit runs default and monitoring-off mock plans. |
| Original Bicep | [bicep](bicep/main.bicep) | Deploys the two disks in an existing resource group. Both default and customized disk snapshots were compared with AVM Bicep. |
| AVM Terraform | [AVM_Terraform](AVM_Terraform/main.tf) | Uses the published disk module for each disk. Three credential-free mock plans cover the default, monitoring off with a customized environment, and a 60-day workspace. |
| AVM Bicep | [AVM_Bicep](AVM_Bicep/main.bicep) | Uses the published disk module twice at resource-group scope. The Bicep check compares disk IDs, sizes, SKU, zones, location, tags and creation options with the original. |

The AVMs explicitly keep the starter's disk export settings (`AllowAll` and public network access enabled). A principal authorized to generate a disk SAS can use it over a public endpoint. Verify any existing private endpoint or export restriction against the deployment plan. [Disk SAS and network policies](https://learn.microsoft.com/en-us/rest/api/compute/disks/create-or-update?view=rest-compute-2025-04-01)

### AVM Terraform

Use Terraform 1.9 or later in the 1.x series. The starter pins the disk module at 0.5.0, AzureRM at 4.58.0, AzAPI at 2.14.0 and Random at 3.9.1. Run the following in `AVM_Terraform/`. The first initialization needs access to the Terraform Registry and GitHub. [Published Terraform disk module](https://registry.terraform.io/modules/Azure/avm-res-compute-disk/azurerm/0.5.0)

```sh
terraform init -backend=false
terraform validate
terraform test
```

For an Azure plan, set `ARM_SUBSCRIPTION_ID`, authenticate with the target subscription and run `terraform plan` using your intended backend. Terraform creates `rg-managed-disks-zrs-<environment>`, plus a user-assigned identity and a Log Analytics workspace by default. Set `enable_monitoring = false` to omit both supporting resources. The original fixes workspace retention at 30 days. AVM Terraform honors `log_retention_days` with the same 30-day default. Neither variant exports guest diagnostics.

The AVM disk addresses are `module.disk["os"].azurerm_managed_disk.this` and `module.disk["data"].azurerm_managed_disk.this`. For an existing installation, back up state, map `azurerm_managed_disk.zrs_os` and `azurerm_managed_disk.zrs_data` to those addresses, and verify a plan against the existing resource IDs. Preserve the original backend and resource group, workspace and identity addresses if adopting the whole stack. For a separate deployment, use a distinct resource group and state. Keep one state owner per disk.

### AVM Bicep

Build from `AVM_Bicep/` with `bicep build main.bicep`. For the local comparison with the original, run `python tests/validate.py` there with Bicep CLI 0.49.2 on PATH. The first restore needs access to the Microsoft Container Registry. The module is pinned at 0.6.1. [Published Bicep disk module](https://github.com/Azure/bicep-registry-modules/tree/avm/res/compute/disk/0.6.1/avm/res/compute/disk)

Azure preview uses `az deployment group what-if --resource-group <resource-group> --template-file main.bicep`. Both Bicep variants default to the target group's location and omit workload monitoring. Reusing the same group and environment targets the same disk IDs. Review the what-if before adopting existing disks.

AVM usage telemetry defaults off in both languages. Opt in with `enable_avm_telemetry` for Terraform or `enableAvmTelemetry` for Bicep. Verification used local mock plans and snapshots. Regional provisioning, VM attachment and data durability require an Azure deployment.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $4.17 | $126.72 | $1,520.64 |
| Including example usage | $4.62 | $140.52 | $1,686.24 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
