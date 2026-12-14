# Private Link DNS in a secured Virtual WAN

Resolve an Azure Blob account’s normal HTTPS hostname from a branch, a workload spoke and a separate operations spoke. Each Azure region has one secured virtual hub and a connected extension VNet for Azure DNS Private Resolver. This example uses the Azure public cloud’s Blob namespace.

| Caller | DNS path | Expected answer |
| --- | --- | --- |
| Workload or operations spoke | Regional Azure Firewall DNS proxy → regional resolver inbound endpoint → linked private zone | The storage account’s private endpoint IP |
| Branch client | Branch DNS conditional forwarder for `blob.core.windows.net.` → reachable regional inbound endpoint | The same private endpoint IP |
| Azure client resolving a corporate name | Firewall proxy → private resolver → outbound endpoint → corporate DNS | The corporate server’s answer |

For a single-region workload, keep only the `east` entry in [the topology](topology.example.json). The extension isolates DNS infrastructure from the workload and operations VNets. Only the extension has a private zone link. For two regions, use both entries. Each has its own firewall, resolver and private storage account. Both extensions link to the same private zone. The second resolver can answer a branch query when the first resolver is unavailable. Storage recovery in a failed region is a separate workload concern.

## Configure the infrastructure

Choose globally available storage account names, nonoverlapping routable prefixes, and available static IPs in the inbound and private endpoint subnets. Supply the corporate DNS addresses, its fully qualified suffix and the branch CIDR. Use an existing or separately configured site-to-site VPN or ExpressRoute connection for the branch. Permit UDP and TCP 53 between the forwarders, and TCP 443 from approved clients to the private endpoints. Configure the branch conditional forwarder for `blob.core.windows.net.` with the regional inbound addresses. The initial client query uses that public suffix.

Both entry points deploy [the same regional resources](regional.json). Terraform creates its resource group. Bicep targets an existing resource group. In the companion directory, generate a Terraform input file from the reviewed topology and preview the changes:

```powershell
$profile = Get-Content ./topology.example.json -Raw | ConvertFrom-Json
@{ topology = $profile } | ConvertTo-Json -Depth 8 | Set-Content terraform/region.auto.tfvars.json
terraform -chdir=terraform init
terraform -chdir=terraform plan
```

For Bicep, pass the same object as the `topology` parameter. For example, in a `.bicepparam` file beside `topology.example.json`:

```bicep
using './bicep/main.bicep'
param topology = loadJsonContent('./topology.example.json')
```

Private routing intent directs private hub traffic through Azure Firewall. The policy permits DNS forwarding and HTTPS to the configured storage accounts. Each regional firewall sends its diagnostic logs to Log Analytics. Before production use, verify the route tables, both branch transports, DNS and HTTPS from each client network, certificate validation and storage authorization. Record failover timing against the workload’s recovery objective.

## Reproduce the local checks

Run `terraform -chdir=terraform test` after initialization. Run the following from this folder with Bicep CLI, CoreDNS and Python available:

```text
python -m pip install -r tests/requirements.txt
python tests/check_graph.py --bicep bicep
python tests/query_paths.py --coredns coredns
```

The graph check evaluates single- and two-region deployments, the hub connections, zone links, routing intent, private endpoints and firewall rules. The DNS test runs separate local servers and verifies the actual CNAME and address over UDP and TCP from two spoke clients and a branch. It also stops the preferred regional resolver, checks corporate forwarding and NXDOMAIN, and demonstrates the incorrect public answer produced by forwarding only the Private Link suffix. Azure-assigned firewall addresses, private data-plane connectivity, branch routing and managed DNS behavior need a connected environment.

Microsoft’s designs cover [Private Link DNS in Virtual WAN](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-virtual-wan-dns-guide), [a single-region workload](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-virtual-wan-dns-single-region-workload) and [the virtual hub extension pattern](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-virtual-wan-dns-virtual-hub-extension-pattern).

From an Azure test host attached to the provided reader identity, run `tests/probe.ps1 -Account <account> -ExpectedAddress <endpoint-ip> -ClientId <probe-client-id>`. The probe checks the normal DNS answer, signs in using the specified managed identity and lists at most one container over HTTPS. The identity has Blob Data Reader on the configured accounts. Each regional workspace collects StorageRead events as well as firewall diagnostics.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $96.33 | $2,930.10 | $35,161.20 |
| Including example usage | $96.33 | $2,930.14 | $35,161.68 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
