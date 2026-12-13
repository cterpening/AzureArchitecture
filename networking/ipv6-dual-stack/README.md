# Private IPv6 hub-and-spoke foundation

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

The `networking` catalog entry records passing local Terraform and Bicep checks for the peering, subnet rules, diagnostics and optional probe configuration. Azure sandbox deployment is unverified.

Build one regional hub and one spoke that exchange IPv4 and IPv6 traffic over Azure VNet peering. The optional lab places a private Debian VM on each side. Each VM connects to the other VM’s SSH service over both address families and reports the result through managed boot diagnostics.

This starter implements the peering, dual-stack address allocation, subnet security and monitoring portion of Microsoft’s IPv6 transition architecture. It creates fresh networks. The broader reference also covers four spokes, workload load balancers, Azure Virtual Network Manager, Azure Firewall for IPv4, IPv6 inspection appliances, internet egress, ExpressRoute and VPN coexistence. Those are separate deployment decisions. Peering provides direct, nontransitive connectivity. [Microsoft architecture guide](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/ipv6-architecture)

## What gets created

| Component | Default | With a probe SSH public key |
| --- | --- | --- |
| Network | Two VNets, one private workload subnet in each, and two directional peerings with VNet access | Same |
| Subnet policy | One NSG per subnet permits new TCP/22 connections from the opposite subnet using separate IPv4 and IPv6 rules. A lower-priority rule denies other incoming connections. | Same |
| Monitoring | One Log Analytics workspace, 30-day retention, VNet protection alerts, and NSG event and rule-counter logs on both sides | Same. Managed VM boot diagnostics also capture probe output when workspace monitoring is disabled. |
| Endpoints | Subnets are ready for private workloads | Two Debian 13 Gen2 VMs, two Standard SSD OS disks and two NICs. Each NIC has primary IPv4 and secondary IPv6. Both VMs have managed boot diagnostics and a system-assigned identity with no role grants. |

Both implementations tag supported resources with `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter` and `DataClassification`. Override the example ownership and classification for your organization. The VNet and NSG diagnostics provide resource logs. Packet flows and end-to-end reachability require separate evidence. [Azure network diagnostics reference](https://learn.microsoft.com/en-us/azure/virtual-network/monitor-virtual-network-reference)

For the traffic path and how to interpret packet-probe results, see the [architecture notes](ARCHITECTURE.md).

On a fresh deployment, disabling monitoring omits the Log Analytics workspace and its four diagnostic settings. On an existing Terraform deployment, the same change plans their removal. Review retention requirements before approving workspace deletion. In an existing Bicep deployment, incremental mode leaves those resources active. To stop export, remove the starter’s diagnostic settings from both VNets and both NSGs, then retain or remove the workspace according to your retention policy.

## Address plan

Reserve a nonoverlapping IPv4 /16 and IPv6 /48. The templates derive the first two IPv4 /20 and IPv6 /56 networks, then the first /24 and /64 subnet within each. These example unique local IPv6 addresses are for private routing. Confirm your own allocations before peering other networks.

| Role | Default subnet prefixes | Optional private endpoints |
| --- | --- | --- |
| Hub | `10.42.0.0/24`, `fd42:617a:7572::/64` | `10.42.0.10`, `fd42:617a:7572::a` |
| Spoke | `10.42.16.0/24`, `fd42:617a:7572:100::/64` | `10.42.16.10`, `fd42:617a:7572:100::a` |

Subnet default outbound access is disabled. Workloads that need internet updates require a separately designed egress path. The probes use the image’s installed Python and SSH service. Debian’s Azure images support DHCPv6 in the guest. The NSGs allow return traffic for established connections. Administrative access from another network requires a private access path and its own narrowly scoped allow rule. [DHCPv6 in Azure Linux images](https://learn.microsoft.com/en-us/azure/load-balancer/load-balancer-ipv6-for-linux) · [Debian Azure image names](https://wiki.debian.org/Cloud/MicrosoftAzure)

## Preview and local verification

Use either implementation in its own dedicated resource group. Running both against the same resources creates conflicting ownership. For an authenticated preview, select the intended Azure subscription and use a principal permitted to read the deployment scope and preview the resources. Deployment needs permissions for Network, Operational Insights, Insights diagnostics, and Compute if probes are enabled. Terraform creates the group and requires subscription-level group creation permission. Bicep targets an existing group and leaves its ownership and tags with the caller.

**Terraform** uses [main.tf](terraform/main.tf) and [terraform.tfvars.example](terraform/terraform.tfvars.example). Offline validation uses Terraform 1.11 or later and AzureRM 4.58.0. From this starter directory run:

```sh
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
```

For an authenticated preview, copy the example inputs, select the active subscription for AzureRM 4, and run a plan. To include both probes, set the key before running the plan. The key must be an OpenSSH RSA **public** key of at least 2048 bits.

```sh
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
export ARM_SUBSCRIPTION_ID="$(az account show --query id -o tsv)"
# Optional: export TF_VAR_probe_ssh_public_key="$(cat ~/.ssh/id_rsa.pub)"
terraform -chdir=terraform plan
```

**Bicep** uses [main.bicep](bicep/main.bicep) and [parameters.example.json](bicep/parameters.example.json). Run the local compiler and snapshot tests from the starter directory with Python 3 and the standalone Bicep CLI on PATH. For an authenticated preview, supply your existing test group.

```sh
python bicep/tests/validate.py --bicep bicep
python -m unittest discover -s tests -p test_probe.py
az deployment group what-if --resource-group "$RG" \
  --template-file bicep/main.bicep --parameters @bicep/parameters.example.json
# To include probes, append: --parameters probeSshPublicKey="$(cat ~/.ssh/id_rsa.pub)"
```

The Terraform mocks exercise both peerings, the default diagnostics, alternate CIDRs, both probe VMs with monitoring off, and rejection of a misaligned IPv6 parent. The Bicep suite compiles ARM, evaluates the defaults, shipped sample and an alternate deployment with probes, and verifies that pointing a peering at itself breaks the test. Local validation used Terraform 1.13.5, AzureRM 4.58.0 and Bicep 0.49.2. These checks ran without deploying to Azure. Platform routing, quotas, marketplace image availability and guest startup require a sandbox.

## Observe a deployed lab and clean up

A fresh probe runs once at boot. It retries each private connection for up to ten minutes and records `DUALSTACK IPv4 … TCP/22 PASS`, `DUALSTACK IPv6 … TCP/22 PASS`, or `TIMEOUT` on the serial console. Read both VMs' logs using an identity permitted to retrieve boot diagnostics. Substitute your actual group and VM names if you changed the defaults.

```sh
for vm in vm-dualstack-dev-hub vm-dualstack-dev-spoke; do
  az vm boot-diagnostics get-boot-log --resource-group "$RG" --name "$vm" | grep DUALSTACK
done
```

If data is missing, first check both peering states, NIC addresses, guest startup and the two subnet NSGs. The probe tests TCP/22 between the named VMs. It does not exercise internet routes, load balancing, or hybrid transit. [Probe implementation](probe.py)

Peering data transfer and ingested or retained logs can incur charges. The optional VMs and disks incur additional charges. For a dedicated Terraform deployment, review `terraform -chdir=terraform plan -destroy`, then use `terraform -chdir=terraform destroy` with the original state and variables. For a dedicated Bicep test group, verify it contains only lab resources before removing it with `az group delete --name "$RG"`.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 3 mock plans run locally. The workload uses [avm-res-network-virtualnetwork 0.23.0](https://registry.terraform.io/modules/Azure/avm-res-network-virtualnetwork/azurerm/0.23.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/ipv6-dual-stack/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/virtual-network 0.10.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/virtual-network/0.10.2/avm/res/network/virtual-network).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.38 | $11.50 | $138.00 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
