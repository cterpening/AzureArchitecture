# Access a multitenant App Service from on premises

Employees use the app's normal HTTPS hostname over an existing ExpressRoute or site-to-site VPN connection. A regional Premium v3 Linux App Service runs the sample Node application. Private Link carries inbound traffic, and regional VNet integration sends the application's private data traffic through Azure Firewall. [Microsoft reference architecture](https://learn.microsoft.com/en-us/azure/architecture/web-apps/guides/networking/access-multitenant-web-app-from-on-premises)

## Network and identity

| Connection | Path and policy |
| --- | --- |
| Office to web or SCM | Forward `azurewebsites.net` to the hub DNS Private Resolver inbound endpoint. Azure DNS supplies the public-to-private CNAME and private A records. Gateway transit connects the office to the endpoint spoke. Its ingress NSG admits TCP 443 from the configured office prefix. Use the original web or SCM hostname for certificate validation. |
| App to private data | A separate app spoke provides the delegated integration subnet. A user-defined route sends the data endpoint subnet to the hub firewall. Its application rules permit the app subnet to Blob and Key Vault over HTTPS and Azure SQL in Proxy mode on TCP 1433. The data NSG admits the firewall source and denies other clients. Existing hub policy must use the private DNS zones for these destinations. |
| Application identity | The system-assigned app identity has Storage Blob Data Reader on this account and Key Vault Reader on this vault. `GET /dependencies` lists at most one item from each service and returns status only. The sample leaves SQL application access to the database owner. SQL supports Microsoft Entra authentication only. |
| Administration and logs | FTP and SCM basic publishing credentials are disabled. App Service HTTP logs go to the provisioned Log Analytics workspace. Use a private administration host and Entra credentials for SCM, Azure SQL and data-plane management. The hub owner controls firewall and gateway diagnostics. |

Both spokes peer only with the existing transit hub, which owns the gateway, firewall and resolver. Reserve `10.90.0.0/24` and `10.91.0.0/24` for the spokes and use nonoverlapping on-premises and hub ranges. The four endpoint groups are App Service `sites` (includes SCM DNS), SQL `sqlServer`, Storage `blob` and Key Vault `vault`. All four services disable public ingress. The app sample uses Azure public-cloud service audiences and DNS suffixes.

## Deploy

Use one implementation. The operator needs rights to create the workloads, peer both spokes with the existing hub, link private zones, create a firewall policy rule collection group and grant the app's two data roles. Use one subscription and region for this example. Select a unique DNS-safe 5–15 character lowercase alphanumeric prefix, a real Entra SQL administrator group, an unused firewall rule collection group priority, and your office CIDR. Check the firewall policy's higher-priority network/application rules and DNS configuration for overrides.

- Terraform provisions a new resource group. Copy `terraform/terraform.tfvars.example` to `terraform/terraform.tfvars`, edit the inputs and run `terraform -chdir=terraform init`, `terraform -chdir=terraform plan -out=private.tfplan` and `terraform -chdir=terraform apply private.tfplan`.
- Bicep uses a resource group you supply. Edit a copy of `bicep/example.bicepparam`. Run `az deployment group what-if --resource-group <app-rg> --parameters bicep/example.bicepparam`, then `az deployment group create` with the same arguments.
- Existing enterprise private zones can be reused. Supply `existing_zone_group` or `existingZoneGroup` containing all four zones already linked to the resolver hub. The deployment adds the two new spoke links for each zone. Otherwise it creates four zones and links all three VNets.
- Apply conditional forwarding on the office DNS servers. On Windows DNS, use `./dns/configure-windows-forwarder.ps1 -ResolverIp <inbound-ip> -DnsServer <office-dns> -WhatIf` to preview, then run without `-WhatIf`. Reach the inbound endpoint on UDP and TCP 53. The same zone covers the SCM hostname. Organizations with separate DNS management can use their existing forwarder tooling.

## Verify

From the office, resolve both output hostnames via office DNS. Confirm their addresses belong to `10.91.0.128/26`, then make HTTPS requests to the web root and `/dependencies`. The anonymous SCM request requires authentication. From an external network verify that a public address does not serve the app. Verify the office route and gateway return path, firewall application-rule logs for Blob and Key Vault, public network denials on each dependency and SQL TLS using the original server FQDN from an authorized integration client. Azure SQL data access requires an administrator-provisioned contained user and database permissions.

`terraform test` in `terraform/` executes full mock plans for fresh DNS, existing DNS and two invalid inputs. `python tests/check_deployment.py --bicep <bicep>` evaluates equivalent ARM deployments. `python tests/exercise.py --openssl <openssl>` runs the sample application, two CoreDNS servers, TLS endpoints, Linux forwarding and scoped credential adapters on disposable local Docker networks. It verifies UDP and TCP forwarding, web and SCM TLS, public and unauthorized source denial, the app's authenticated Blob/Key Vault requests, and recovery after DNS and egress interruptions. Docker needs the local ranges 172.27.16.0/24 through 172.27.19.0/24 available. The local adapters model App Service, private endpoints, firewall application rules, Entra tokens and data metadata APIs. Azure routing, DNS zone-group registration, managed identity propagation, Azure SQL and provider enforcement require the live checks above.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $4.91 | $149.25 | $1,790.97 |
| Including example usage | $5.38 | $163.63 | $1,963.57 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
