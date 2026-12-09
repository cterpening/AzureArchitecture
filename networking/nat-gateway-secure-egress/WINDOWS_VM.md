# Deploy and operate the private Windows VM

The opt-in VM runs Windows Server 2025 Datacenter Azure Edition on a Standard_D2s_v5 in zone 1. Bastion provides browser-based RDP. NAT Gateway supplies internet egress for the workload subnet. The managed OS disk and a separate 32 GiB data disk are Premium SSDs. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/n-tier/windows-vm)

## Terraform

Set `enable_windows_vm = true` alongside `project_name` in your local `terraform/terraform.tfvars`. Supply the administrator password from your secret manager or enter it at the Bash prompt below. Use 12–123 characters that meet the Azure Windows complexity policy. The login defaults to `vmoperator` and can be changed with `windows_admin_username`. Terraform marks the password sensitive. Its state and saved plan files can contain it, so restrict access and use an encrypted backend.

```bash
read -rsp 'Windows administrator password: ' TF_VAR_windows_admin_password
echo
export TF_VAR_windows_admin_password
terraform -chdir=terraform init
terraform -chdir=terraform plan
terraform -chdir=terraform apply
unset TF_VAR_windows_admin_password
```

## Bicep

Create a local `bicep/windows.bicepparam` with your deployment settings and a reference to an existing Key Vault secret. The vault must allow ARM template deployment and the deployment identity needs the vault deployment action. Reuse the original deployment naming inputs when adding the VM to an existing network. [Key Vault parameter references](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/key-vault-parameter)

```bicep
using './main.bicep'
param projectName = 'myworkload'
param environment = 'prod'
param enableWindowsVm = true
param windowsAdminPassword = az.getSecret('<subscription-id>', '<vault-resource-group>', '<vault-name>', '<secret-name>')
```

```bash
az deployment group what-if -g rg-myworkload-prod -p bicep/windows.bicepparam
az deployment group create -g rg-myworkload-prod -p bicep/windows.bicepparam
```

## Operate and validate

1. Find the machine using Terraform output `windows_vm_name` or Bicep output `windowsVmName`. In the VM portal, open **Connect → Bastion**. Sign in with the configured Windows administrator account.
2. Open Disk Management, identify the blank 32 GiB attached disk at LUN 0, and initialize and format it before assigning a drive letter. Check the disk identity and existing partitions on subsequent visits before making changes.
3. Inspect managed boot diagnostics in the VM portal. Validate outbound connectivity with a destination you control. Its logs can show the NAT public IP or an address within the NAT prefix. Check that an RDP connection originating from another workload subnet is denied.
4. Windows patch orchestration and assessment are platform-managed. To repeat the same Marketplace release, set `windows_image_version` or `windowsImageVersion` to a specific regional image version. Review availability with `az vm image list --location eastus2 --publisher MicrosoftWindowsServer --offer WindowsServer --sku 2025-datacenter-azure-edition --all --output table`. Azure Backup retention, guest log collection and recoverability requirements depend on the workload.

## Adopt the updated network

Terraform 1.7 or later releases the old `azurerm_network_watcher.main` state address without deleting the regional watcher. Azure allows one watcher per subscription and region and normally enables it automatically. A new Windows deployment uses the existing network service without creating or looking up a watcher. On upgrade, inspect the saved plan for a state-only removal of the watcher and check that no watcher or retained flow log is scheduled for deletion or replacement. Take care with the watcher's resource group during subsequent cleanup. Deleting that group can also delete the shared watcher and its flow logs. [Azure Network Watcher FAQ](https://learn.microsoft.com/en-us/azure/network-watcher/frequently-asked-questions) · [Terraform state-only removal](https://developer.hashicorp.com/terraform/language/state/remove)

If this state already manages an NSG flow log, set `enable_legacy_nsg_flow_log = true` before planning. The default uses the previous starter's watcher name and group. For a flow log already owned by another regional watcher, set `legacy_network_watcher = { name = "NetworkWatcher_eastus2", resource_group_name = "NetworkWatcherRG" }` to its **actual existing parent**. Changing parent can require replacement, and Azure no longer accepts new NSG flow logs. Leave legacy logging off on a fresh deployment. The disposable migration test runs `python terraform/tests/test_watcher_adoption.py` with Terraform 1.13.5 and checks the previous resource address receives the plan action `forget`.

The VM defaults off. Both formats preserve existing valid flow-log storage names. When the old generated name exceeds Azure Storage's 24-character limit, the template generates a shorter name with a uniqueness suffix. Bicep now defaults the Bastion subnet to /26. If an existing Bastion uses /27, keep its original input during review. Confirm adjacent space is available and schedule a supported resize or Bastion migration before changing the subnet. Review the what-if and retain existing flow-log records. [Bastion subnet requirements](https://learn.microsoft.com/en-us/azure/bastion/configuration-settings)

## Costs and cleanup

Enabling the VM adds Windows compute and two managed disks. Deallocating the VM stops compute billing. Disks, NAT Gateway, Bastion and public IPs continue billing. Terraform plans removal of the VM and its disks when you disable the feature. Preserve required data before applying that change. A Bicep incremental deployment retains resources created by a previous run when their condition becomes false. After retaining data, remove the VM, its NIC, dedicated NSG and detached data disk deliberately, or delete the dedicated lab resource group. This single-VM design can lose service during repair or failure.

## Local tests

```bash
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
```

The suites exercise network-only and Windows configurations, missing and short credentials, the custom Bastion CIDR, data disk, trusted launch, boot diagnostics, NIC rules and Bicep storage naming. Regional image/size capacity, interactive sign-in, guest disk initialization and observed NAT traffic require an Azure environment.
