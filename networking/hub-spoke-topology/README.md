# Hub-Spoke Network Topology on Azure

## Summary
This implementation provides a reusable hub-spoke network topology for Azure based on Microsoft Azure Architecture Center guidance. It establishes a centralized hub virtual network for shared services and one or more spoke virtual networks for application workloads, with peering, route control, optional Azure Firewall deployment, and operational outputs for extending the topology in enterprise environments.

## Choose a starter

All four entry points support an optional [spoke-to-spoke connection](SPOKE_CONNECTIVITY.md). Connect a named pair directly, or send their traffic through Azure Firewall with a directional HTTPS rule.

Choose one row below for your deployment. Start with the native Terraform or Bicep folder if you want to read the resource declarations directly. The Azure Verified Modules (AVM) folders build the same topology with reusable modules. The two Terraform configurations manage their own resource group and use different state addresses for the virtual networks and subnets. For a side-by-side trial, give the AVM variant its own state and a dedicated resource group.

| Implementation | Run from | Local verification |
|---|---|---|
| Native Terraform | [terraform/](terraform/) | Mock plans for the default topology, firewall off and monitoring off |
| Terraform with Azure Verified Modules (AVM) | [AVM_Terraform](AVM_Terraform/) | Mock plans for the default topology, independent firewall and monitoring opt-outs, and a custom spoke |
| Native Bicep | [bicep/](bicep/) | Compiled template, two-spoke peering, conditional firewall and two parameter round trips |
| Bicep with Azure Verified Modules (AVM) | [AVM_Bicep](AVM_Bicep/) | Compiled modules and local deployment snapshots compared with the original Bicep for defaults, the shipped sample and a custom spoke with the firewall off |

## Source
- Browse Index: https://learn.microsoft.com/en-us/azure/architecture/browse/
- Original Source Article: https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/hub-spoke
- Source Status: Implemented

## Classification
- Category: networking
- Implementation Status: implemented
- Solution Slug: `hub-spoke-topology`

## What the starters provision

All four starters default to one hub, two spokes, subnet NSGs, bidirectional VNet
peering, and an enabled Standard Azure Firewall with a static public IP and
spoke routes to the firewall. They reserve subnets for Bastion and a virtual
network gateway but **do not deploy** Bastion, VPN/ExpressRoute Gateway,
private DNS, or a firewall policy or allow rules. The firewall's deny-by-default
behavior means a spoke default route is not proof of working outbound traffic.

| Area | Both Terraform variants | Both Bicep variants |
|---|---|---|
| Resource group | Creates and manages the group; location defaults to East US | Targets an existing group; location defaults to that group's location |
| Firewall and spoke routes | Enabled by default, including the shipped example | Enabled by default, including the shipped example |
| Monitoring | Optional, on by default: one Log Analytics workspace with hub diagnostics and firewall diagnostics if enabled | Not provisioned; configure separately |
| Managed identity | Creates an unassigned user-assigned identity | Not provisioned |
| Gateway transit and deletion lock | Off by default, with explicit opt-in | Off by default, with explicit opt-in |

**Cost and deployment:** The default firewall, public IP and log ingestion are
billable. For a **new** network-only lab, set `enable_firewall = false` and
`enable_monitoring = false` in Terraform, or `enableFirewall = false` in
Bicep. Review the plan or what-if before changing flags on an existing instance:
disabling the firewall can remove the firewall, its IP, or spoke routes.
Use isolated resources; do not delete an existing shared resource group as
cleanup. This starter is not a full copy of the Microsoft reference deployment.

**Local checks:** From the starter directory, initialize Terraform with `terraform -chdir=terraform init -backend=false`,
run `terraform -chdir=terraform validate`, and run `terraform -chdir=terraform test` with Terraform 1.7 or
newer for the mock-provider tests. Run the offline Bicep regression checks with
`python bicep/tests/validate.py`. These checks do not deploy anything or prove
reachability, subscription quota, policy, or regional SKU/zone availability.
The Hub-spoke GitHub Actions workflow defines separate checks for each implementation.
See the [starter validation checklist](../../STARTER_VALIDATION.md).

## Architecture Overview
The hub-spoke topology separates shared infrastructure from application landing zones:

- **Hub VNet**: Central location for shared connectivity, DNS forwarding, Azure Firewall, Bastion, VPN gateway, or ExpressRoute gateway
- **Spoke VNets**: Workload-specific network segments for applications, data platforms, or environments
- **VNet Peering**: Low-latency Azure backbone connectivity between hub and spokes
- **Routing Controls**: User-defined routes direct traffic to centralized security appliances when enabled
- **Network Security Groups**: Baseline subnet-level traffic controls for hub and spoke workloads
- **Optional Firewall**: Azure Firewall in the hub to inspect and govern east-west and north-south traffic
- **Extensibility**: Additional spokes and shared services can be added without redesigning the topology

## Key Features
- Reusable hub-spoke networking starter, not a production landing zone
- Terraform and Bicep starters with the same core network topology and documented differences
- Configurable number of spoke virtual networks
- Optional Azure Firewall and route tables for centralized egress
- Dedicated subnets for gateway, firewall, bastion, and shared services
- VNet peering with forwarded traffic and gateway transit options
- NSG support for hub shared services and spoke workload subnets
- Outputs for VNet names, IDs, subnet IDs, route tables, and peering resources

## Deployed Azure Resources

### Core Resources
- **Resource Group**: Logical container for all networking resources
- **Hub Virtual Network**: Central connectivity and shared services network
- **Spoke Virtual Networks**: Isolated application or environment-specific networks
- **Subnets**: Segmented hub and spoke subnets for shared services and workloads
- **Network Security Groups**: Baseline subnet protection
- **Virtual Network Peerings**: Bidirectional peering between hub and spokes

### Optional Resources
- **Azure Firewall**: Centralized network security and egress inspection
- **Firewall Public IP**: Public endpoint for Azure Firewall
- **Route Tables**: User-defined routing from spokes to firewall
- **GatewaySubnet**: Reserved subnet for VPN Gateway or ExpressRoute Gateway
- **AzureBastionSubnet**: Reserved subnet for Azure Bastion
- **Private DNS / DNS Forwarders**: Not deployed by default, but topology is ready to host them in the hub

## Prerequisites
- Azure subscription with permissions to create networking resources
- Original Terraform uses CLI 1.5 or later. The AVM variant requires Terraform 1.12 or later in the 1.x series. Use 1.13.5 to reproduce the local tests.
- For Bicep, use Azure CLI with Bicep support.
- Familiarity with Azure virtual networking, peering, and routing
- Chosen non-overlapping IP address ranges for hub and spoke VNets
- Optional: Security architecture decision on centralized egress inspection

## Architecture Components

### Hub Network
The hub network hosts shared platform services and connectivity services. In this implementation, the hub VNet includes:
- `GatewaySubnet` for future VPN/ExpressRoute connectivity
- `AzureFirewallSubnet` for Azure Firewall when enabled
- `AzureBastionSubnet` for secure administrative access expansion
- `shared-services` subnet for shared platform components such as DNS forwarders, jump hosts, or management appliances

### Spoke Networks
Each spoke network represents an isolated workload boundary:
- Dedicated address space per spoke
- Default application subnet for workload deployment
- Optional route table association to force egress through Azure Firewall
- Peering back to the hub with forwarded traffic enabled

### Peering Model
For each spoke, the implementation creates:
- Hub-to-spoke peering
- Spoke-to-hub peering

This supports:
- Centralized shared services access
- Optional gateway transit
- Optional centralized traffic inspection with Azure Firewall

## Configuration Options

### Terraform Variables
Key parameters in `terraform/variables.tf`:

```hcl
resource_group_name
location
hub_vnet_name
hub_address_space
shared_services_subnet_prefix
gateway_subnet_prefix
azure_firewall_subnet_prefix
azure_bastion_subnet_prefix
spokes
enable_firewall
firewall_sku_tier
enable_gateway_transit
allow_gateway_transit_to_spokes
tags
```

### Bicep Parameters
Use the checked-in [ARM parameters example](bicep/parameters.example.json). The `spokes` value is an array of objects; copy the sample so the required VNet and subnet names are included rather than reconstructing it from this README.

## Deployment Instructions

### Using Terraform

These commands start in the repository root. For a previously deployed network, reconnect its existing state first. [Existing Terraform deployments](../../README.md#existing-terraform-deployments)

1. **Initialize Terraform**:
   ```bash
   cd networking/hub-spoke-topology/terraform
   terraform init
   ```

2. **Configure Variables**:
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   # Edit terraform.tfvars with your values
   ```

3. **Plan Deployment**:
   ```bash
   terraform plan -out=tfplan
   ```

4. **Apply Configuration**:
   ```bash
   terraform apply tfplan
   ```

### Using Bicep
See [bicep/README.md](bicep/README.md) for Bicep-specific deployment steps.

### Using Bicep with Azure Verified Modules

The Bicep AVM starter uses the published Virtual Network module 0.10.2 for the hub, spokes and their subnets. The peering module waits for both networks and their subnets. It creates the hub-to-spoke peering before the reverse peering. Set `enableAvmTelemetry=true` to opt in to AVM usage telemetry. Both Bicep starters omit Log Analytics workspaces and workload diagnostics. [Pinned Virtual Network module](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/virtual-network/0.10.2/avm/res/network/virtual-network)

From the Hub-spoke directory, run the following local check with Python 3 and Bicep CLI 0.49.2. The first restore downloads the pinned module from Microsoft's public registry. The check compares subnet associations, both peering directions, firewall routes and all six outputs against the original Bicep starter. Snapshot values for a firewall's allocated private IP remain symbolic until Azure provisions it.

```sh
python AVM_Bicep/tests/validate.py
```

For an Azure preview, use the existing Bicep parameters file and an existing resource group. Append `enableFirewall=false` to preview a new network without the firewall or its routes. On an existing network, an incremental ARM deployment can leave previously created firewall resources in place. Review the current subnet associations and inventory before changing this switch.

```sh
az deployment group what-if --resource-group "$RESOURCE_GROUP" \
  --template-file AVM_Bicep/main.bicep --parameters @bicep/parameters.example.json
```

### Using Terraform with Azure Verified Modules

The AVM variant pins Azure's Virtual Network module at 0.23.0 for the hub, spokes and their subnets. Each workload subnet receives its NSG and, when the firewall is enabled, its route table through the module. The variant explicitly enables the subnet outbound-access setting to match the original Terraform starter. AzureRM resources manage the peerings, firewall, routes and diagnostics. [Pinned Virtual Network module](https://registry.terraform.io/modules/Azure/avm-res-network-virtualnetwork/azurerm/0.23.0)

`enable_avm_telemetry` controls the module's usage telemetry and defaults to `false`. Independently, `enable_monitoring` defaults to `true` and sends hub and firewall diagnostics to the workspace. With the firewall off, the hub keeps its diagnostics.

From the repository root, run these checks with Terraform 1.13.5 and Python 3. Initialization downloads the pinned modules and providers. The Python check runs the four Terraform mock plans and inspects the planned telemetry resources. It runs without Azure credentials.

```sh
cd networking/hub-spoke-topology/AVM_Terraform
terraform init -backend=false
terraform validate
python tests/check_plans.py
```

For a live plan, configure the variant's own state, authenticate to Azure and set `ARM_SUBSCRIPTION_ID`. Copy the [Terraform example](terraform/terraform.tfvars.example) to `terraform.tfvars` **inside `AVM_Terraform/`**, edit its resource group and network settings, then run `terraform init` and `terraform plan` from that directory. The default firewall and workspace incur charges if applied. For a network-only lab, set both `enable_firewall` and `enable_monitoring` to `false`. The same directory and state are needed for the destroy preview.

## Teardown

For a Terraform lab, run `terraform plan -destroy` from the same implementation folder using the original state and
inputs. Review what the preview would remove, and only then run
`terraform destroy` if all affected resources belong to the lab. Terraform
manages the resource group in this starter; do not put unrelated resources in it.

For Bicep, group deletion is appropriate only if you created a dedicated lab
group and verified it contains nothing else. In a shared group, use the deployment
outputs and inventory to remove only the lab resources. Remove any lab deletion
lock you enabled before teardown.

## Post-Deployment Configuration

### Verify Virtual Networks and Peerings
```bash
az network vnet list --resource-group <rg-name> --output table
az network vnet peering list --resource-group <rg-name> --vnet-name <hub-vnet-name> --output table
```

### Review Effective Routes
```bash
az network nic show-effective-route-table --ids <nic-id>
```

### Validate Firewall Configuration
```bash
az network firewall show --resource-group <rg-name> --name <firewall-name>
az network route-table list --resource-group <rg-name> --output table
```

## Security Considerations

### Network Segmentation
- Use separate address spaces per spoke and environment
- Keep shared services in the hub and application workloads in spokes
- Apply NSGs per subnet with least-privilege rules

### Egress and Inspection
- Use Azure Firewall or a network virtual appliance for centralized egress inspection
- Force spoke default routes through the hub when compliance requires traffic inspection
- Avoid direct internet exposure for private workloads unless explicitly intended

### Connectivity Governance
- Use gateway transit only when needed
- Avoid mesh peering between spokes unless explicitly justified
- Prefer centralized DNS, logging, and security controls in the hub

## Operational Considerations
- Plan IP ranges early to prevent overlap as new spokes are added
- Monitor peering status and effective routes after changes
- Keep firewall policies and route tables versioned with infrastructure code
- Consider dedicated subscriptions or management groups for enterprise-scale deployments
- Introduce Private DNS Zones and DNS forwarders in the hub for name resolution consistency

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $30.12 | $916.15 | $10,993.80 |
| Including example usage | $30.50 | $927.73 | $11,132.76 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->

- VNet peering incurs data transfer charges
- Azure Firewall adds significant hourly and data processing cost
- Public IPs, Bastion, and gateways increase baseline network spend
- Centralizing shared services can reduce duplicated infrastructure across spokes

## Known Gaps
- VPN Gateway and ExpressRoute Gateway are not deployed by default
- Firewall policy objects and application/network rules are not included
- Private DNS zones and DNS forwarders are not included
- No workload VMs or PaaS private endpoints are deployed in the spokes
- Spoke definitions are sample-oriented and should be tailored to enterprise IP plans

## Next Steps
- Add gateway resources for on-premises or branch connectivity
- Introduce Azure Firewall Policy and rule collections
- Add Private DNS Zones and linking for private endpoints
- Extend spokes with workload templates such as web, app, and data tiers
- Integrate with Azure Policy and platform landing zone governance
