# Hybrid DNS forwarding

This configuration lets a workload VNet resolve on-premises records and lets on-premises clients resolve names in an Azure Private DNS zone. It assumes an existing spoke VNet with Azure-provided DNS and a working VPN or ExpressRoute route between on-premises DNS and the resolver hub. Keep the Azure and on-premises zone names distinct. Use addresses and namespaces owned by your organization. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/hybrid/hybrid-dns-infra)

Supply the following Terraform inputs alongside the starter's normal parameters. Bicep accepts the same values in `forwardingDomain`, `onPremDnsServers` and `hybridDns` using the field names `zoneName`, `recordName`, `ipv4Address` and `workloadVnetId`.

```hcl
forwarding_domain        = "corp.example."
on_premises_dns_servers  = ["192.168.10.8", "192.168.10.9"]
hybrid_dns = {
  zone_name        = "az.example"
  record_name      = "db"
  ipv4_address     = "10.20.2.4"
  workload_vnet_id = "/subscriptions/<subscription-id>/resourceGroups/<workload-group>/providers/Microsoft.Network/virtualNetworks/<spoke>"
}
```

Both the resolver VNet and workload VNet link to the Azure private zone. The workload also links to the outbound ruleset for `corp.example.`. The Azure configuration creates a DNS record for the supplied application address. Supply the address of an existing application if traffic tests are needed. Keep DNS port 53 reachable over UDP and TCP between the on-premises servers and the inbound endpoint, and from the outbound endpoint subnet to the on-premises targets.

## Configure the on-premises side

Read the actual allocated inbound address from Terraform with `terraform output -raw inbound_endpoint_ip`. For Bicep, use the deployment's `inboundEndpointId` output and run the following read.

```sh
az resource show --ids "$INBOUND_ENDPOINT_ID" --api-version 2022-07-01 --query 'properties.ipConfigurations[0].privateIpAddress' -o tsv
```

Configure a conditional forwarder for `az.example` on each recursive DNS service used by on-premises clients. With BIND, add this zone to the appropriate internal view. Replace the example IP with the allocated inbound address. Run `named-checkconf` on the complete configuration and reload it using the site's regular process. If the zone is already locally authoritative, review its records and ownership before changing the zone.

```bind
zone "az.example" {
    type forward;
    forward only;
    forwarders { 10.10.0.4; };
};
```

## Verify the two paths

Install the pinned DNS dependency with `python -m pip install -r ../split-dns/requirements.txt` from this directory. Run the first command on a client using the on-premises recursive service. Run the second from an Azure VM in the linked workload VNet, after publishing the representative on-premises record. Repeat with `--tcp`. An unexpected address set or DNS lookup failure exits unsuccessfully.

```sh
python verify.py 192.168.10.8 db.az.example 10.20.2.4
python verify.py 168.63.129.16 erp.corp.example 192.168.10.20
```

For a credential-free check, run `python test_forwarding.py --coredns /path/to/coredns` with CoreDNS 1.15.0. It starts two loopback listeners with distinct authoritative zones and forwards queries between them. It checks TCP and UDP, missing and extra answer addresses and unknown names. Azure routing, deployed conditional forwarders, real client answers and application connectivity need verification on both connected networks.
