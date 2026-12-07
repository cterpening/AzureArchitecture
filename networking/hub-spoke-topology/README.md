# Hub-Spoke Network Topology on Azure

## Summary
This implementation provides a reusable hub-spoke network topology for Azure based on Microsoft Azure Architecture Center guidance. It establishes a centralized hub virtual network for shared services and one or more spoke virtual networks for application workloads, with peering, route control, optional Azure Firewall deployment, and operational outputs for extending the topology in enterprise environments.

## Source
- Browse Index: https://learn.microsoft.com/en-us/azure/architecture/browse/
- Original Source Article: https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/hub-spoke
- Source Status: Implemented

## Classification
- Category: networking
- Implementation Status: implemented
- Solution Slug: `hub-spoke-topology`

## Terraform and Bicep: what is actually provisioned

Both starters default to one hub, two spokes, subnet NSGs, bidirectional VNet
peering, and an enabled Standard Azure Firewall with a static public IP and
spoke routes to the firewall. Both reserve subnets for Bastion and a virtual
network gateway but **do not deploy** Bastion, VPN/ExpressRoute Gateway,
private DNS, or a firewall policy or allow rules. The firewall's deny-by-default
behavior means a spoke default route is not proof of working outbound traffic.

| Area | Terraform | Bicep |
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

**Local checks:** Initialize Terraform with `terraform init -backend=false`,
run `terraform validate`, and run `terraform test` with Terraform 1.7 or
newer for the mock-provider tests. Run the offline Bicep regression checks with
`python bicep/tests/validate.py`. These checks do not deploy anything or prove
reachability, subscription quota, policy, or regional SKU/zone availability.
The Hub-spoke GitHub Actions workflow runs both checks for changes to this starter.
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
- Terraform 1.5.0 or later OR Azure CLI with Bicep support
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
Key parameters in `variables.tf`:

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

1. **Initialize Terraform**:
   ```bash
   cd networking/hub-spoke-topology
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

## Teardown

For a Terraform lab, run `terraform plan -destroy` using the original state and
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
