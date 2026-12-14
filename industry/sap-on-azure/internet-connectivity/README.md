# SAP internet connectivity

This deployment publishes Fiori and WebGUI through a zonal WAF_v2 Application Gateway in the connectivity hub. The gateway terminates public HTTPS and opens a second, certificate-validated TLS connection to either of two SAP Web Dispatchers inside the production application subnet. SAProuter and SAP Cloud Connector run on private hosts in a separate perimeter VNet. The matching hub and workload peerings permit forwarded traffic. The existing SAP production VNet must already have a two-way peering to the hub. The spokes have no direct peering. This follows the article's public Application Gateway option for web clients and central Azure Firewall option for SAP support and BTP. [SAP internet connectivity design](https://learn.microsoft.com/azure/architecture/guide/sap/sap-internet-inbound-outbound)

| Initiator | Destination and port | Enforcement |
| --- | --- | --- |
| Fiori client | Public gateway TCP 443 → private Web Dispatcher TCP 443 | Host/SNI match, prevention-mode WAF, blocked Web Dispatcher administration path, private CA validation and `/sap/public/ping` health checks |
| Authorized SAP support peer | Existing Azure Firewall public IP TCP 3299 → SAProuter TCP 3299 | Source-restricted DNAT and perimeter NSG, with SNC authentication and routing controlled by SAProuter |
| SAProuter | Named support peers TCP 3299 or named SAP servers TCP 3200 | Stateful firewall network rules and production application NSG |
| Cloud Connector | Exact regional BTP hosts TCP 443 or named private SAP servers TCP 44300 | HTTPS FQDN rules, role-specific network rules and production application NSG |

The workload deployment installs four VMs from pinned, generalized Azure Compute Gallery image versions. The SAP team supplies supported images for Web Dispatcher, SAProuter and Cloud Connector. The cloud deployment provisions private NICs, VM identities, boot diagnostics and metrics. Activate the product-specific service, credentials and trust through the customer's licensed configuration process. Each Web Dispatcher must answer the health check with HTTP 2xx and present a certificate valid for the public SAP host name. The example uses application instance 00. Change its exact service ports in both policy and production NSGs if your SAP instances use different ports.

## Existing services and inputs

Use three availability zones with WAF_v2 support, a dedicated Application Gateway subnet in the connectivity hub, an existing Azure Firewall associated with the supplied policy and public/private addresses, two monitoring workspaces, and an RBAC-enabled Key Vault. The versionless listener secret must contain an exportable PFX with its private key. Supply the public root CA that signs the dispatchers' server certificates in PEM form. Check Key Vault network reachability for Application Gateway, role-assignment permissions, and certificate rotation. Configure public DNS for the new gateway address and private resolution for the SAP and BTP hosts. The externally owned firewall should already export network, NAT and application logs. Review parent and higher-priority inherited rule collections for broader allows that could override these restrictions. [Key Vault certificates for Application Gateway](https://learn.microsoft.com/azure/application-gateway/key-vault-certs) · [End-to-end TLS](https://learn.microsoft.com/azure/application-gateway/ssl-overview)

Copy `example.json` and substitute actual Azure resource IDs, approved support network prefixes, tenant-specific BTP host names and pinned private images. Reserve two unused static IPs in the SAP application subnet. Supply the private SAP application IPs and the correct primary subnet from the existing SAP deployment. The sample uses documentation-only public IPs and sample subscriptions. The prepare command emits matching parameters for the two owners plus a fragment for the existing SAP root.

```sh
python prepare.py --config /secure/edge.json --ssh-key /secure/admin.pub \
  --backend-ca /secure/dispatcher-root.pem --directory /secure/sap-edge
```

## Deployment order

Arrange private management for the perimeter VMs through the existing administration service, such as Azure VM Run Command and a private software repository. Validate the required guest-agent, update, DNS, certificate-status and monitoring endpoints against the connectivity team's policies. This profile's application rules grant access only to the named BTP hosts.

1. Apply the generated `production.tfvars.json` alongside the SAP starter's existing parameters, or merge `production.parameters.json` into its normal Bicep parameters. For deployments managed by the whole-landscape driver, copy the generated `internet_edge` value into the landscape configuration and rerun its production site deployment. The app NSG then admits the gateway, SAProuter and Cloud Connector only to the specified private destinations and ports. Its route table sends traffic for the perimeter CIDR to the firewall. The return path to the hub WAF uses the existing hub peering. If the existing application subnet already has a separately managed route table, merge the perimeter route into its owning configuration before adoption to preserve its other routes.
2. Deploy `workload-side` in the SAP workload resource group. It creates a separate perimeter VNet with its own NSG and default and production-prefix routes to the firewall, the perimeter-to-hub peering, the two perimeter VMs and two production Web Dispatcher VMs. The VMs have no public NICs.
3. Deploy the hub root in the connectivity hub resource group, using a free rule-collection-group priority. This completes the reciprocal peering, installs the source-specific firewall rules and creates the HTTPS gateway and WAF with certificate-secret-scoped access. Wait for RBAC propagation, check the gateway's backend health and then point the approved public DNS record at its assigned IP.

Terraform uses the normal `init`, `plan` and `apply` commands in each root. Use separate state and set `ARM_SUBSCRIPTION_ID` to each root's owning subscription. Bicep uses `az deployment group what-if` and `az deployment group create` with that subscription and resource group. Examples below show the preview commands from this directory. Use the existing deployment and state for the production SAP root.

```sh
ARM_SUBSCRIPTION_ID="$WORKLOAD_SUB" terraform -chdir=workload-side/terraform init
ARM_SUBSCRIPTION_ID="$WORKLOAD_SUB" terraform -chdir=workload-side/terraform plan -var-file=/secure/sap-edge/workload.tfvars.json
ARM_SUBSCRIPTION_ID="$HUB_SUB" terraform -chdir=terraform init
ARM_SUBSCRIPTION_ID="$HUB_SUB" terraform -chdir=terraform plan -var-file=/secure/sap-edge/hub.tfvars.json
az deployment group what-if --subscription "$WORKLOAD_SUB" -g "$WORKLOAD_RG" -f workload-side/bicep/main.bicep -p @/secure/sap-edge/workload.parameters.json
az deployment group what-if --subscription "$HUB_SUB" -g "$HUB_RG" -f bicep/main.bicep -p @/secure/sap-edge/hub.parameters.json
```

## Acceptance

Run `python tests/check_deployment.py --bicep /path/to/bicep` for the generated inputs and three deployment graphs. Run `python tests/exercise_traffic.py --openssl /path/to/openssl` for the local packet drill. It uses HAProxy, nftables, a private test CA and separate Linux networks. It checks both TLS hops, both dispatchers, dispatcher failure, a denied administration request, authorized and unauthorized support connections, the Cloud Connector's private port and BTP SNI restrictions, and interruption and restoration of the production return route. The local TCP echo exercises the SAProuter transport path. The local TLS services represent SAP application and BTP endpoints.

On the deployed system, inspect the gateway's backend health and access/WAF logs, confirm a normal Fiori login and the denied administration path, rotate the certificate, and drain one Web Dispatcher under change control. Have an approved support peer verify the SNC handshake and `saprouttab` permissions, confirm the external support path refuses a different source, then check the Cloud Connector subaccount tunnel, its registered BTP endpoints and a private backend request. Use Network Watcher effective routes or packet captures to confirm symmetric private returns, and verify the firewall logs report the expected source and target. Record the regional firewall policy, vendor host trust, SAP authentication and actual application transactions as live evidence.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity only · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $15.67 | $476.69 | $5,720.28 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
