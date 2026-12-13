# Modular Azure Sandbox

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Start with one shared virtual network. Add a peered application network, a shared Azure Bastion host and a private Ubuntu jump box as the experiment grows. The module switches are validated by both infrastructure entry points. This starter implements the network and Linux management portion of Microsoft’s Azure Sandbox. The article also describes AD DS, Azure Firewall, private endpoints, registries, storage, SQL/MySQL and VPN. Those components, domain membership and image-level developer tools are separate work. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/guide/azure-sandbox/azure-sandbox) · [Terraform](terraform/main.tf) · [Bicep](bicep/main.bicep)

| Configuration | Resources and access |
| --- | --- |
| Shared, default | Shared VNet, reserved /26 Bastion subnet, and optional Log Analytics workspace with shared-network diagnostics. |
| Application network | Second VNet, two peering directions, private workload subnet and NSG denying unsolicited inbound traffic. |
| Management | Standard Bastion with native-client support and a static public IP in the shared VNet. The workload subnet admits TCP 22 only from its dedicated Bastion subnet. Requires the application network. |
| Linux jump box | One Ubuntu Server 24.04 LTS VM in the application subnet with a private NIC, SSH key authentication, Trusted Launch, managed boot diagnostics, and a system-assigned identity. Requires the management configuration. The optional Entra operator group gets Reader on the VM, its NIC, the peered application VNet and Bastion. |

The controls appear in Terraform’s [variables](terraform/variables.tf) and Bicep’s `modules` parameter. In both, the reserved subnet is separate from the application subnet. The application subnet disables default outbound access. No public IP is attached to the VM. This version supplies no Internet egress for guest package installation. An organization that needs it should provide approved egress, patch sources and associated policy before installing software. Standard Bastion and the optional workspace can incur charges even when the VM is deallocated.

## Preview and stage

Use one Azure public-cloud subscription, an approved region and a dedicated lab group. Confirm the chosen addresses do not overlap on-premises or peered networks. Network slot 0 yields `10.1.0.0/16` shared and `10.2.0.0/16` application. Use an integer slot from 0 through 63 to select a different pair. `enable_monitoring` (`enableMonitoring` in Bicep) defaults to true. It sends `VMProtectionAlerts` to the workspace, and `BastionAuditLogs` when Bastion is enabled. Private Link to Azure Monitor and guest telemetry require additional configuration. [VNet diagnostic category](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/supported-logs/microsoft-network-virtualnetworks-logs) · [Bastion diagnostic category](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/supported-logs/microsoft-network-bastionhosts-logs)

Terraform 1.7 or later and AzureRM 5.16.0 create a resource group named `rg-<prefix>`. Set `ARM_SUBSCRIPTION_ID`, select the appropriate Azure CLI subscription and use the local state or remote backend your organization requires. The shipped [Terraform sample](terraform/terraform.tfvars.example) enables the peered network.

AzureRM 5 leaves resource provider registration to the subscription owner. Ensure `Microsoft.Network` is registered for the shared network. The VM option also uses `Microsoft.Compute`, and audit logging uses `Microsoft.OperationalInsights` and `Microsoft.Insights`. Bastion reader assignments require role assignment permission at the configured scopes. When upgrading an existing sandbox, save the current state, run `terraform -chdir=terraform init -upgrade` and inspect the plan for replacement, role or routing changes before applying. All eleven local mock cases use 5.16.0. [AzureRM 5 migration guide](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/website/docs/guides/5.0-upgrade-guide.html.markdown)


```sh
terraform -chdir=terraform init
terraform -chdir=terraform plan -var-file=terraform.tfvars.example
```

Bicep deploys into an existing dedicated group. Edit a sibling copy of the [Bicep sample](bicep/network-only.bicepparam) and preview it from this directory.

```sh
az deployment group what-if -g <resource-group> -p bicep/network-only.bicepparam
```

To enable the full lab, supply the Terraform inputs below in a local tfvars file. Use the complete public key from an OpenSSH RSA key pair of at least 2048 bits. For Bicep use `applicationNetwork`, `bastion`, `linuxJumpbox`, `sshPublicKey` and optionally `operatorGroupId`. Keep the private key with the operator or their credential agent. The test fixture is suitable only for local unit tests. The deployment identity needs resource-creation permissions and permission to assign the four Reader roles if a group is supplied. Operators also need a corresponding guest SSH credential. Group membership alone does not grant Linux login. [Bastion peered-network requirements](https://learn.microsoft.com/en-us/azure/bastion/vnet-peering) · [Native client prerequisites](https://learn.microsoft.com/en-us/azure/bastion/native-client)

```hcl
modules = {
  application_network = true
  bastion             = true
  linux_jumpbox       = true
  ssh_public_key      = "replace with the complete ssh-rsa public key"
}
```

After reviewing your plan, use `terraform -chdir=terraform apply -var-file=<local-file>` or `az deployment group create -g <resource-group> -p bicep/local.bicepparam`. Check regional support for Standard Bastion, Trusted Launch, the chosen VM size and the Canonical image before applying. Choose the `linux_admin_username` / `linuxAdminUsername` that owns the key or retain `sandboxops`.

## Verify management and clean up

Use the `bastion_name` and `linux_vm_id` Terraform outputs or the `bastionName` and `linuxVmId` Bicep outputs. From a machine with Azure CLI's Bastion extension and the operator’s private key, connect with:

```sh
az network bastion ssh --resource-group <resource-group> --name <bastion-name> --target-resource-id <linux-vm-id> --auth-type ssh-key --username sandboxops --ssh-key <private-key-path>
```

Verify the guest hostname and that the NIC has a private IP only. Check that both peerings report `Connected`, the source and destination NSGs permit the chosen path, and the session appears in the workspace’s Bastion audit logs after ingestion. The supplied SSH key must match the guest account. Actual login, permissions, routes, diagnostic ingestion and image availability require a live environment.

The VM, disk, public IPv4, Bastion, peer traffic and monitoring can generate charges. Deallocating the VM reduces compute charges; the disk and Bastion remain billable. Preserve any required data and verify that the group contains only lab resources. Preview teardown with `terraform -chdir=terraform plan -destroy -var-file=<local-file>` and then use `terraform -chdir=terraform destroy -var-file=<local-file>`. Deselecting Bicep module flags on an incremental deployment leaves existing resources in place. For a dedicated disposable Bicep lab, delete the entire resource group after confirming its membership and backup requirements. Preserve any external operator identity and SSH key according to your retention policy.

## Local validation

From this directory run:

```sh
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
```

The Terraform plans and Bicep snapshots cover shared networking, peering, Bastion, private VM management, and the Linux workload option. They check peering endpoints, restricted ingress, role scopes, NAT and disk attachment. Negative cases reject invalid combinations.

## Single Linux VM with outbound access

For Microsoft's single Linux VM design, enable `application_network`, `bastion`, `linux_jumpbox` and `linux_workload` in the Terraform `modules` object and supply your SSH public key. In Bicep use `applicationNetwork`, `bastion`, `linuxJumpbox`, `linuxWorkload` and `sshPublicKey`. The last flag adds a Standard NAT gateway with a dedicated static public address on the workload subnet and a 32 GiB Premium SSD attached at LUN 0. The VM NIC remains private. Bastion reaches it across the peered network. NAT supplies outbound internet access to all hosts on the workload subnet and incurs hourly and data charges. [Microsoft Linux VM architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/n-tier/linux-vm)

After connecting through Bastion, identify the new disk by its Azure LUN and inspect its filesystem and existing data before mounting it. The starter leaves guest partitioning, formatting and backup policy to the workload owner. Check the observed outbound address against the NAT address using an approved endpoint. Verify recovery from a backup before keeping important data on this host. Disabling the Terraform feature plans deletion of the managed data disk. Preserve the disk's contents first. Review Bicep what-if and the independently managed disk before removing the feature from an existing deployment.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 13 mock plans run locally. The workload uses [avm-res-network-natgateway 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-network-natgateway/azurerm/0.4.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py governance/azure-sandbox/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/nat-gateway 2.1.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/nat-gateway/2.1.1/avm/res/network/nat-gateway).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
