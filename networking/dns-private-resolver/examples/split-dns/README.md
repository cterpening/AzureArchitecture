# Resolve one web app through public and private DNS

The public record for `orders.example.org` is a CNAME to an existing Front Door endpoint. Within the resolver VNet, that same name is the apex of a private zone with an A record for the private Application Gateway listener. The exact-host zone keeps sibling names in the public namespace available. The Azure DNS public zone must already be delegated. The starter changes one public record, creates the private zone and links it to the resolver VNet. Front Door, the gateway, enterprise connectivity, TLS certificates and origin protection are inputs to this DNS portion of the design. [Microsoft split-brain architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/networking/split-brain-dns)

Set `split_dns` alongside the existing Terraform inputs. Replace the illustrative domain, resource group and endpoints with your own. For Bicep supply `splitDns` with `publicZoneName`, `publicZoneResourceGroup`, `recordLabel`, `frontDoorHostname` and `gatewayPrivateIpv4`.

```hcl
split_dns = {
  public_zone_name           = "example.org"
  public_zone_resource_group = "rg-public-dns"
  record_label               = "orders"
  front_door_hostname        = "edge-123.z01.azurefd.net"
  gateway_private_ipv4       = "172.20.10.8"
}
```

Before rollout, verify the custom domain on Front Door, the private gateway listener's certificate and host binding, and the public origin's access controls. Inspect current public and private records for the exact hostname and coordinate ownership or Terraform import before replacing it. Keep independent domain-verification TXT records as directed by your Front Door configuration. Forward the **exact application hostname** from corporate DNS to the resolver's inbound endpoint across the private connection. Avoid a forwarding rule that sends that same name from Azure back to the corporate DNS servers.

Run the verifier once where the chosen public and enterprise recursive DNS servers can be reached. Use their IP addresses. It checks both wire responses and returns a failure if either path serves the wrong answer.

```sh
python -m pip install -r requirements.txt
python -m unittest discover -v
python verify_views.py --name orders.example.org --front-door edge-123.z01.azurefd.net --gateway 172.20.10.8 --public-resolver <public-resolver-ip> --private-resolver <corporate-resolver-ip>
```

The DNS tests use two loopback UDP servers. The Bicep suite checks the evaluated public record's resource group, private zone and resolver link. Terraform mock plans check defaults, enabled records and rejection of a public gateway address. After deployment, also test HTTPS with the original hostname from each network, check the certificate and confirm the intended ingress in the logs. Public recursive caches can continue to serve a previous answer for its original TTL. Keep a record of the previous DNS values for rollback.
