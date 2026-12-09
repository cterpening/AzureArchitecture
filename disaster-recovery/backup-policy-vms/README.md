# Policy-driven VM backup

Terraform and Bicep create a geo-redundant Recovery Services vault, enable cross-region restore and soft delete, and schedule a standard VM backup at 02:00 in the configured time zone (UTC by default). The policy retains seven daily points, four Sunday weekly points and 12 first-Sunday monthly points. Monitoring sends vault logs to Log Analytics. Both templates initially enroll zero VMs.

## Bicep

Run in the starter directory. The target resource group must already exist in the intended subscription. Set `location` to the region of the VMs. A new vault must be configured for geo-redundant storage before enrolling the first VM.

```sh
bicep build bicep/main.bicep
python bicep/tests/validate.py --bicep bicep
az deployment group what-if --resource-group <vault-resource-group> --template-file bicep/main.bicep
```

Supply `protectedVms` as a list of distinct resource-group and VM names in the vault subscription and region. Each named VM is enrolled in the new policy. Check whether it already has protection, whether its disk types and security settings support Standard policy and whether the operator can protect it. Preserve existing recovery points when changing vaults or policies. Omitting an enrolled VM from a later incremental Bicep deployment leaves its existing backup configuration in place. Removing Terraform `vm_ids` entries can plan a change to existing protection. Review such changes and the vault retention before applying. Azure charges for protected instances and backup storage. [VM support matrix](https://learn.microsoft.com/en-us/azure/backup/backup-support-matrix-iaas) · [VM backup policies](https://learn.microsoft.com/en-us/azure/backup/backup-azure-arm-userestapi-createorupdatepolicy)

The local Bicep tests evaluate both the empty default and enrollment of two synthetic VMs in different resource groups, including monitoring opt-out. Restore-point creation and cross-region recovery require live Azure verification.
