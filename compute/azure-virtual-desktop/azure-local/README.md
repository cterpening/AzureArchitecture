# Publish an application from Azure Local through Azure Virtual Desktop

Azure hosts the pool, application group, workspace and broker diagnostics. An inventoried, Arc-enabled Windows VM on an existing Azure Local instance runs the published **Profile Pad** RemoteApp. The sample lets the pilot user save a note inside an FSLogix container on a local SMB share and check its digest after reconnecting. [Azure Local reference architecture](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-local-workload-virtual-desktop)

## Bring an authorized Azure Local guest

- Use a supported Azure-registered Azure Local system, resource bridge, custom location and a supported Windows Enterprise multi-session VM enabled for guest management. Verify the VM has an active Windows license, Azure Connected Machine and FSLogix Apps. Eligible AVD user licenses, the Azure Local service fee and the AVD-on-Azure-Local fee for active session-host vCPUs apply. [Requirements, support and licensing](https://learn.microsoft.com/en-us/azure/virtual-desktop/azure-local-overview)
- This pilot uses AD DS domain-joined hosts, identities synchronized with Entra, and a dedicated AD-authenticated SMB share. Configure its share permissions and per-user filesystem ACLs for FSLogix. Use the same share on every inventoried pilot guest. Plan outbound broker access, DNS, domain connectivity, SMB, the Azure Arc agent endpoints and the host's Azure verification requirements. [FSLogix storage permissions](https://learn.microsoft.com/en-us/fslogix/how-to-configure-storage-permissions) · [AVD endpoints](https://learn.microsoft.com/en-us/azure/virtual-desktop/required-fqdn-endpoint)
- Use one Azure Local-only pool. Supply the tenant's pilot security group object ID, a supported AVD metadata location, an existing Azure resource group and a Log Analytics workspace. The platform deployment identity needs resource and role-assignment permissions at these scopes. The enrollment operator needs read access to the Arc machine and its Azure Local VM instance, AVD read and registration-token permissions, and guest admin rights through Kerberos-authenticated WinRM over HTTPS. Put the guest FQDN on its TLS certificate. Prefer a separate read-only identity for monitoring. [Azure Local quickstart](https://github.com/Azure/RDS-Templates/blob/1d60e227b53cca5f808554382c32347d8a455e62/ARM-wvd-templates/HCI/QuickDeploy/CreateHciHostpoolQuickDeployTemplate.json)

## Create the broker resources

Use one of these formats from this directory. Both publish the same RemoteApp, assign the **Desktop Virtualization User** role to the pilot group, route broker health events to your workspace and create a pool-scoped Reader identity for enrollment monitoring. Default resource tags can be overridden with `tags`.

```powershell
az deployment group create -g $group -f main.bicep -p location=$region pilotGroupId=$pilotGroup logAnalyticsWorkspaceId=$logs --query properties.outputs.enrollment.value -o json | Set-Content enrollment.json
```

```powershell
$env:ARM_SUBSCRIPTION_ID = az account show --query id -o tsv
$env:TF_VAR_resource_group_name = $group
$env:TF_VAR_location = $region
$env:TF_VAR_pilot_group_id = $pilotGroup
$env:TF_VAR_log_analytics_workspace_id = $logs
terraform init
terraform apply
terraform output -json enrollment | Set-Content enrollment.json
```

## Register the session host

Create `inventory.json` with the **existing** Arc machine resource ID and the custom location of its Azure Local VM instance. Include every host already in this pool. Each host needs a unique domain FQDN. The inventory acts as the expected host list during enrollment and verification.

```json
{
  "customLocationId": "/subscriptions/<subscription>/resourceGroups/<cluster-rg>/providers/Microsoft.ExtendedLocation/customLocations/<location>",
  "domainName": "corp.example",
  "profileShare": "\\\\nas.corp.example\\avd-profiles",
  "hosts": [
    {"fqdn":"avd01.corp.example","arcMachineId":"/subscriptions/<subscription>/resourceGroups/<guest-rg>/providers/Microsoft.HybridCompute/machines/avd01"}
  ]
}
```

Install Az.Accounts on the administration workstation, authenticate with `Connect-AzAccount`, and obtain Microsoft's production AVD Agent and Agent Boot Loader MSI packages. The guide links both downloads. Keep the management workstation and this checkout trusted. [Agent downloads and registration](https://learn.microsoft.com/en-us/azure/virtual-desktop/add-session-hosts-host-pool)

```powershell
./Install-SessionHost.ps1 -DeploymentJson enrollment.json -InventoryJson inventory.json -Fqdn avd01.corp.example -AgentMsi ./Microsoft.RDInfra.RDAgent.Installer-x64.msi -BootloaderMsi ./Microsoft.RDInfra.RDAgentBootLoader.Installer-x64.msi
```

The installer checks Arc connectivity, the VM's HCI custom location and computer name, existing pool membership, and the RemoteApp feed. It verifies the Windows domain and guest services over WinRM, configures the SMB profile, compiles the app on the specified guest and installs the signed broker agent packages. It reuses a valid token or issues a two-hour pool token and passes it as a SecureString within the authenticated session. A healthy, already registered host skips token issuance. Run one enrollment job per host at a time. If your application-control policy requires publisher signatures, publish a signed build of the sample executable through your normal software distribution process before the pilot. The installer waits for the expected host to report **Available**. [HCI VM instance API](https://learn.microsoft.com/en-us/rest/api/stackhci/virtual-machine-instances/get?view=rest-stackhci-2024-01-01)

## Verify a live user session

1. Have the licensed pilot user open **Profile Pad** from the Windows App workspace. Confirm the displayed computer name and the **FSLogix profile attached** status. Save a distinctive note and record its SHA-256 outside the session.
2. Keep the app open and run the command below from the authorized administration workstation. It joins the active broker session ID to the actual Windows process and owner, checks the FSLogix session registry and configured SMB provider, then hashes the user's file. It does not print the note contents.
3. Sign out completely so the VHDX detaches. Relaunch as the same pilot user and confirm the saved note and digest. With multiple session hosts, drain the original host during an approved pilot and rerun verification against the second enrolled host. This demonstrates profile access across hosts.

```powershell
./Test-PilotSession.ps1 -DeploymentJson enrollment.json -InventoryJson inventory.json -Fqdn avd01.corp.example -UserPrincipalName pilot@corp.example -ExpectedDigest '<saved-sha256>'
```

## Local verification

```powershell
terraform init
terraform test
python tests/test_infra.py --bicep bicep
pwsh -NoProfile -File tests/Broker.Tests.ps1
python tests/test_app.py
```

The Windows app test compiles the actual WinForms executable with the .NET Framework compiler, drives its save button and opens the persisted profile in separate Windows processes. PowerShell fixtures cover matching and mismatched Arc locations, mixed-pool rejection, token reuse and the live evidence command's process, user and digest checks. The Terraform plan and Bicep snapshot verify the published executable, pilot assignment and diagnostics. Real Azure Local hardware, Arc connectivity, Microsoft broker registration, FSLogix VHDX attachment and licensed user launch need the authorized environment above.

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · eastus2 (test example)**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
