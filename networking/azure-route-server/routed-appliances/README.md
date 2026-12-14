# Regional BGP appliances and an inter-hub SD-WAN

Attach two Linux network virtual appliances in distinct availability zones to an existing Azure Route Server. Each VM accepts BGP from the Route Server, terminates authenticated WireGuard tunnels and forwards traffic on its Azure NIC. The guest uses FRRouting to exchange only the explicitly listed IPv4 prefixes. The standby prepends its ASN on outbound advertisements to both sides. With equal routing policies elsewhere, the shorter primary path carries traffic in both directions. Route Server programs Azure routes. It does not forward workload packets.

## One region

1. Deploy or identify a Route Server, an appliance subnet in the same hub, a monitoring workspace and an RBAC-enabled Key Vault. Peer the workload spokes to the hub and configure gateway transit where needed for spoke route learning. Check that no overriding UDR prevents the intended route. [Azure Route Server FAQ](https://learn.microsoft.com/en-us/azure/route-server/route-server-faq)
2. Build a generalized Linux gallery image with [the guest installer](guest/install.sh). It installs FRRouting, WireGuard and the Azure identity libraries. Supply a pinned version in the target VM region.
3. Start from [the single-region profile](region.example.json). Replace documentation addresses, resource IDs, the SSH public key, and WireGuard public keys. Reserve the appliance subnet addresses and use a private ASN distinct from the Route Server and the branch. Each tunnel needs its own private key in Key Vault, the remote public key, the remote public address and UDP port, and a distinct transit prefix, local port and local device name. The profile contains only the secret URI. Each guest retrieves its own keys via managed identity. Rotate a key and its remote public key as a coordinated change.
4. Deploy using [Terraform](terraform/main.tf) or [Bicep](bicep/main.bicep). Terraform creates the appliance resource group. Save the profile as the `region` property in a local Terraform JSON variable file and run `terraform -chdir=terraform init` and `terraform -chdir=terraform plan`. For Bicep, target the appliance resource group and pass the profile as the `region` parameter. Both look up the existing Route Server’s assigned BGP addresses. The deploying principal needs permission for peering in the hub and secret-scoped role assignments in the vault.
5. Configure each branch peer with its reciprocal WireGuard public key, endpoint, transit address and BGP AS. Permit only the expected prefixes in each direction. The example accepts the listed spokes from Route Server and the listed branch prefixes from the overlay. The appliance NSG permits BGP from the Route Server, UDP from the configured external peer CIDRs, and forwarding between the specified network ranges. VM platform metrics go to the selected Log Analytics workspace.

## Two regional hubs

Supply distinct region and ASN profiles, for example [east](region.example.json) and [west](west-region.example.json). Reserve Standard static public IPs in the same subscription, region and zone as each future appliance. Fill in these addresses, their actual ARM IDs, peer public keys and secret URIs in [the hub links](hub-links.example.json). The following command generates the two regional inputs in a new directory:

```text
python mesh.py east.json west.json hub-links.json mesh-profiles
```

Deploy each generated profile to its own region. The reserved IPs let the regional deployments reference their peers before the other region boots. Each NVA connects to its branch and its matching appliance across the regional mesh. The generated policies advertise the remote spoke and branch routes, and preserve the local branch path after loss of the mesh. Since both Azure Route Servers use ASN 65515, FRRouting replaces that ASN on the explicitly permitted advertisements sent to each Route Server. The branch and the inter-hub transport must permit the configured UDP source addresses and ports. [SD-WAN integration with hub-and-spoke networks](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/sd-wan-integration-hub-spoke-network-topologies)

## Local verification

Run `terraform -chdir=terraform test` after initialization. Run `python tests/check_graph.py --bicep bicep` to evaluate the standalone and reserved public IP variants, the two-region mesh, forwarded NICs, peer IDs and ASNs, source-specific rules, vault grants and metrics.

```text
docker build -t azure-nva-lab:local tests
python tests/route_failover.py
python tests/regional_overlay.py
```

The Linux containers run real BGP sessions and encrypted UDP tunnels with throwaway keys. They use isolated bridge networks without masquerading or a default route. The first test carries spoke and branch traffic in both directions, rejects an unapproved route and stops the primary VM surrogate. The second runs two regional BGP hubs, disconnects the inter-hub overlay and verifies route withdrawal, local continuity and recovery. The fixture uses accelerated BGP timers solely for local testing.

In Azure, inspect both Route Server peers’ learned and advertised routes and both spokes’ effective NIC routes. Verify traffic in each direction before and after an appliance shutdown. Record packet loss, convergence, stateful session recovery and behavior under your actual policies, appliance image and transport. The lab measured new-flow reachability. Azure convergence, physical underlay performance and vendor appliances require a target deployment. [Highly available NVA designs](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/network-virtual-appliance-high-availability)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity only · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $4.61 | $140.16 | $1,681.92 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
