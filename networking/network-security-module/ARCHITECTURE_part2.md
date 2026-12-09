# Effective network rules and troubleshooting

The subnet NSG and any NSG on the network interface both affect connectivity. Azure evaluates the lowest-numbered matching rule first. App, data and management have explicit inbound catch-all denies at priority 1000. The web tier has explicit Internet rules for HTTP, HTTPS, RDP and SSH. Azure's default rules still evaluate unmatched traffic, including virtual-network inbound traffic on web. [Rule matrix](ARCHITECTURE_part1.md) · [Azure default NSG rules](https://learn.microsoft.com/azure/virtual-network/network-security-groups-overview#default-security-rules)

Only the web tier explicitly denies outbound traffic to the Internet after its higher-priority allows. Data, app and management retain Azure's default outbound rules. Actual Internet reachability also depends on the subnet's outbound connectivity, routes and any firewall. The data tier accepts new inbound connections from the app subnet on TCP 1433 and 443. NSGs are stateful, so return traffic for an established permitted connection does not need a separate allow.

## Inspect a deployment

List the explicit web rules in the target resource group. Replace the sample names with the deployment's names.

```sh
az network nsg rule list --resource-group rg-network --nsg-name nsg-app-web-prod --output table
```

Use the NIC's effective security rules and Network Watcher IP flow verify to identify which rule allowed or denied a connection. Test application ports from the actual workload subnet with a listener running at the destination. A public-internet test also needs a reachable frontend. [Network Watcher troubleshooting](https://learn.microsoft.com/azure/virtual-network/diagnose-network-traffic-filter-problem) · [Local and deployment tests](TESTING.md)
