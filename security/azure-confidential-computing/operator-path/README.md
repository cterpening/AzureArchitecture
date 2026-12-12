# Audit an operator's path to a private Linux VM

The optional profile enrolls the starter's confidential VM in Microsoft Entra SSH login. The VM receives a private NIC with two ordered inbound rules. TCP 22 from the dedicated Azure Bastion subnet is allowed, and other inbound traffic is denied. A Standard Bastion host is the public HTTPS entry point. An Entra group receives Reader on the host, NIC and VM, plus Virtual Machine User Login on the VM. Azure Monitor sends Bastion sessions and guest authentication events to the supplied Log Analytics workspace. [Multilayered protection for an Azure VM](https://learn.microsoft.com/azure/architecture/solution-ideas/articles/multilayered-protection-azure-vm)

## Deploy and exercise the pilot

Use a new pilot VM with a supported regional SKU. Prepare an Entra group, a Log Analytics workspace and a bootstrap SSH public key held by the recovery operator. The group membership, conditional access rules, SSH certificate validity and egress for the Entra and Azure Monitor agents need to be in place. Select `operator_access` in Terraform or `operatorAccess` in Bicep at the parent starter. In Bicep, pass an empty string for the existing secure adminPassword parameter when selecting operatorAccess. A changed SSH authentication profile can replace an existing VM. Review the plan against the intended pilot. [Microsoft Entra SSH prerequisites](https://learn.microsoft.com/entra/identity/devices/howto-vm-sign-in-azure-ad-linux)

| Terraform input | Bicep input | Value |
| --- | --- | --- |
| `group_id` | `groupId` | Object ID of the pilot operators group |
| `workspace_id` | `workspaceId` | ARM resource ID of the audit workspace |
| `bootstrap_public_key` | `bootstrapPublicKey` | Public SSH key for the local recovery administrator |

The parent allocates `AzureBastionSubnet` at `10.0.2.0/26`. The guest has no public IP address. The Bastion service has a Standard public IP and uses Entra authorization for the native client connection. The provisioned guest uses SSH keys with password authentication disabled. Designate the bootstrap key separately from the everyday operator identity.

As an assigned pilot operator, use a fresh Azure CLI session and run the command below. Record the UTC time, guest address and returned user. Repeat with a second test account from a separate CLI session. For a denial visible at the guest, give that account the same scoped resource discovery rights for this controlled exercise and leave it outside all VM login roles. If a caller lacks Reader, the denial can appear at the Bastion entry point before SSH reaches the VM. [Connect using the Azure Bastion native client](https://learn.microsoft.com/azure/bastion/connect-vm-native-client-linux)

```sh
az network bastion ssh --name <bastion-name> --resource-group <resource-group> --target-resource-id <vm-id> --auth-type AAD
```

Use the two queries below in the target workspace with the exercise's exact resource IDs and UTC range. Retain the guest acceptance and denial records, the corresponding Bastion sessions and the group and role assignments. Verify that the guest was reached from the Bastion subnet.

```kusto
Syslog
| where TimeGenerated between (datetime(2026-12-11 16:00:00) .. datetime(2026-12-11 16:15:00))
| where _ResourceId =~ "<VM resource ID>" and Facility in~ ("auth", "authpriv")
| where ProcessName startswith "sshd"
| project TimeGenerated, Computer, ProcessName, SyslogMessage
| order by TimeGenerated asc
```

```kusto
AzureDiagnostics
| where TimeGenerated between (datetime(2026-12-11 16:00:00) .. datetime(2026-12-11 16:15:00))
| where _ResourceId =~ "<Bastion resource ID>" and Category == "BastionAuditLogs"
| order by TimeGenerated asc
```

## Reproduce the local checks

Run `terraform init -backend=false` and `terraform test` in the parent Terraform folder. From this directory run `python tests/verify_infra.py --bicep bicep` and `python tests/ssh_drill.py` with Docker available. The Bicep test checks both the default and enabled graphs and compares the shared compiled template with its source. To rebuild the Terraform deployment artifact after modifying the module, run `bicep build access.bicep --outfile access.json`.

The OpenSSH drill creates separate client and guest networks, one two-homed SSH gateway and a private guest. An assigned test certificate opened a guest session through the gateway. A different signed principal was refused on the guest. A direct connection from the client network failed, and the guest recorded the successful and failed certificate IDs with the gateway address. Azure Bastion, Entra SSH certificate issuance and delivery to the real workspace remain tenant checks.
