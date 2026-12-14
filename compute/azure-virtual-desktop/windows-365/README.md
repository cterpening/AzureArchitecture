# Windows 365 Enterprise with an Azure network connection

Deploy a dedicated Cloud PC subnet and outbound NAT in an existing Azure resource group. A Microsoft Graph command creates the Entra-joined Azure network connection (ANC), waits for the Windows 365 health checks and creates a provisioning policy linked to that ANC. Microsoft hosts the Cloud PC. These network templates can be deployed independently of the neighboring AVD host pool. [Architecture](https://learn.microsoft.com/en-us/azure/architecture/virtual-desktop/windows-365-azure-network-connection)

## Azure and tenant prerequisites

- Use a subscription in the same Entra tenant as Windows 365, a supported region with an existing dedicated resource group, sufficient subnet addresses and the Windows 365 enterprise application. Each pilot user needs Windows 365 Enterprise, Windows Enterprise E3, Microsoft Intune and Entra ID P1 entitlements. Configure Intune automatic MDM enrollment for the pilot users. Windows 365 also requires an appropriate license in the tenant to manage Cloud PC configuration. [Requirements and licensing](https://learn.microsoft.com/en-us/windows-365/enterprise/requirements)
- Use the tenant-specific service principal **object ID** for Windows 365 (sometimes displayed as Cloud PC). Its application ID is `0af06dc6-e4b5-4f28-818e-e78e62d137a5`. For example, use `az ad sp show --id 0af06dc6-e4b5-4f28-818e-e78e62d137a5 --query id -o tsv`. The templates assign subscription Reader, Windows 365 Network Interface Contributor on the dedicated resource group, and Windows 365 Network User on the VNet. The Azure deployment identity needs resource creation and role assignment permissions at those scopes. Set the optional reader switch to false if a platform team already manages the subscription-level assignment. [Windows 365 RBAC](https://learn.microsoft.com/en-us/windows-365/enterprise/role-based-access)
- Reserve a nonoverlapping subnet in the VNet. The standard public IP is attached to the outbound NAT gateway. For workloads on a corporate private network, configure your peering, VPN or ExpressRoute and the appropriate DNS resolution before the pilot. A topology with custom DNS must also resolve the public Windows 365, Entra, Intune and AVD endpoints. Verify routing, endpoint allowlists and reachable DNS servers against your real region. This sample uses Entra join. Organizations requiring on-premises domain join need working domain connectivity and a hybrid ANC. [Networking requirements](https://learn.microsoft.com/en-us/windows-365/enterprise/requirements-network)
- Use a Graph deployment application with administrator-consented `CloudPC.ReadWrite.All` and a token for Microsoft Graph. A delegated operator also needs suitable Intune/Windows 365 permissions. Configure Windows 365 single sign-on in the tenant. The Azure resource deployment and the Graph client can use separate identities. [ANC API](https://learn.microsoft.com/en-us/graph/api/virtualendpoint-post-onpremisesconnections?view=graph-rest-1.0) · [Provisioning policy API](https://learn.microsoft.com/en-us/graph/api/virtualendpoint-post-provisioningpolicies?view=graph-rest-1.0)

## Deploy the network

From this directory, choose either format. Both return the same four Graph resource identifiers. The examples use PowerShell 7 and an existing resource group. Azure bills for the NAT gateway and standard public IP.

```powershell
$group = 'rg-w365-pilot'
$w365 = az ad sp show --id 0af06dc6-e4b5-4f28-818e-e78e62d137a5 --query id -o tsv
az deployment group create -g $group --template-file network.bicep --parameters windows365PrincipalId=$w365 --query properties.outputs.network.value -o json | Set-Content network.json
```

```powershell
$env:ARM_SUBSCRIPTION_ID = az account show --query id -o tsv
$env:TF_VAR_resource_group_name = $group
$env:TF_VAR_windows_365_principal_id = $w365
terraform init
terraform apply
terraform output -json network | Set-Content network.json
```

The Bicep parameters `vnetPrefix`, `cloudPcPrefix`, `dnsServers` and `assignSubscriptionReader` correspond to Terraform variables `vnet_prefix`, `cloud_pc_prefix`, `dns_servers` and `assign_subscription_reader`.

## Create and verify a pilot

1. Obtain a Graph access token under the consented identity. For an Azure CLI session signed in as the consented service principal, use `$env:GRAPH_ACCESS_TOKEN = az account get-access-token --resource-type ms-graph --query accessToken -o tsv`. Install the client dependency with `python -m pip install requests`. Choose a supported image from `GET https://graph.microsoft.com/v1.0/deviceManagement/virtualEndpoint/galleryImages`. A tenant-specific current image ID avoids pinning an expired gallery image.
2. Run the command below without the group switch. It creates the Entra-joined connection and waits for a completed health check. A `passed` or `informational` outcome permits policy creation. Failed or warning checks display the Graph diagnostic detail. Correct routing, permissions or DNS, retry health checks in Intune, then rerun the command. The policy uses the same ANC's ID in `domainJoinConfigurations`. No user is assigned by this first call. [ANC health checks](https://learn.microsoft.com/en-us/windows-365/enterprise/health-checks)
3. To initiate licensed provisioning, rerun with `--assign-group <pilot-entra-group-object-id> --verify-user <pilot-user-upn>`. Assign only the group intended for this dedicated policy. The command reads back current assignments before changing them, and preserves other groups. It reuses matching named resources on replay and reports configuration drift. Serialize deployments for the same policy in your pipeline. If a Graph creation response is lost, check Intune or Graph for the new object before retrying. Long health and device provisioning can outlive an access token. Refresh the token and repeat the command to resume.
4. The optional device check filters by both policy ID and user and prints the resulting Cloud PC status and any status detail. Graph exposes `status` and `statusDetail` on the beta Cloud PC resource. The commands that change resources use Graph v1.0. Verify the actual Azure NIC in the specified subnet, the user's Cloud PC in Intune and sign-in with Windows App. From the **Cloud PC**, run the HTTPS probe below against a known private application in the connected network. Confirm its expected DNS addresses and HTTP response. The default expects HTTP 200. An application requiring authentication may have a known 401 response. [Cloud PC status fields](https://learn.microsoft.com/en-us/graph/api/resources/cloudpc?view=graph-rest-beta) · [Enterprise assignments](https://learn.microsoft.com/en-us/graph/api/cloudpcprovisioningpolicy-assign?view=graph-rest-1.0)

```powershell
python cloud_pc.py --network network.json --name 'Finance Cloud PC pilot' --image-id '<gallery-image-id>'
python cloud_pc.py --network network.json --name 'Finance Cloud PC pilot' --image-id '<gallery-image-id>' --assign-group '<group-object-id>' --verify-user 'pilot@contoso.example'
python host_probe.py 'https://finance.internal.example/health' --expect 200
```

## Reproduce local checks

```shell
python -m pip install requests cryptography
python tests/test_flow.py
python tests/test_network.py --bicep bicep
terraform init
terraform test
```

The HTTPS fixture exercises the actual client across creation, pagination, health polling, policy assignment, replay, drift, failed Cloud PCs and an application response. Bicep snapshots and Terraform mock plans cover DNS, outbound access and all three RBAC scopes. The tests simulate Graph and start a local private-application endpoint. Microsoft-managed health checks, real licensing and enrollment, desktop sign-in and corporate route reachability require a tenant and a provisioned Cloud PC.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity only · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.20 | $36.50 | $438.00 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
