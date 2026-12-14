# Multiple Virtual WAN hubs per region

This deployment builds two Standard Virtual WAN hubs in each of two regions, a dedicated ExpressRoute gateway per hub and a separate inspection VNet with a two-zone Linux appliance scale set for each hub. Each gateway connects two distinct, provider-provisioned ExpressRoute circuits. No circuit connects two hubs. The workload VNets live in the workload owner's subscription and resource group. [Microsoft reference architecture](https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/massive-scale-azure-architecture)

## Routing

| Traffic | Forwarding |
| --- | --- |
| Two spokes on one hub | The workload table learns the individual VNet prefixes. The local hub forwards directly to the other spoke. |
| Spokes on different hubs | Workload VNets propagate their prefixes to the shared workload and security labels. The source hub forwards to the destination hub over the Virtual WAN backbone. |
| Spoke to office | The workload table sends the office aggregate `172.16.0.0/16` to the local security connection and HA Ports internal load balancer. Its NVA forwards the inspected packet according to the branch route learned by its security table. The primary/backup peerings have weights 200/100. |
| Office to spoke | The branch uses its hub's default table, which sends the local workload aggregate to the same inspection tier. Its security table learns individual workload prefixes. |
| Spoke to Internet | The workload table sends the default route to the local NVA. The supplied policy allows TCP 443, masquerades Internet-bound packets at the appliance and uses an explicit NAT Gateway public address for egress. |

The four local workload aggregates range from `10.0.0.0/16` through `10.3.0.0/16`. Hub subnets use `10.64.0.0/16` and inspection VNets use `10.65.0.0/16`. Workload and security route tables use common propagation labels. Each security VNet propagates directly to its own default table and overrides the identified destinations with its local load balancer address. Static security-connection routes have automatic propagation disabled. Both circuits advertise branch routes to the local security table. More-specific office or spoke prefixes and forced defaults announced by other peers can change the outcome. Review carrier advertisements and the on-premises local preference as part of commissioning.

The appliances expose an HTTP readiness probe to Azure Load Balancer after the shipped nftables policy loads and forwarding starts. The policy permits TLS-port TCP in both directions between local workloads and the office, plus outbound Internet TCP 443. It drops other forwarded traffic. This is a port and state filter. TLS termination and application-layer inspection depend on the appliance software you choose. The VM scale set uses system-managed identity, two instances, two availability zones and managed boot diagnostics. Its HA Ports load balancer sends metrics to the connectivity workspace. Workload VNet metrics go to the separate workload workspace, and the provisioned monitoring identity has Monitoring Reader only in that workload resource group.

## Deployment

Use the same prefix, regions and spoke count in both subscriptions. The default is two workload VNets per hub. The input supports 1–495 per hub, reserving the remaining connection for its security VNet under the reference architecture's four-hub sizing rule. Each workload VNet receives a /25 and one /26 subnet. Confirm current Virtual WAN connection, routing-unit, subscription and VM quotas, local SKU availability, concurrent update limits, carrier throughput and NVA performance before increasing capacity. Two D4s_v5 instances and two routing/ExpressRoute units per hub provide a starting configuration.

1. In the connectivity subscription commission eight ExpressRoute circuits, each with active Azure private peering, a real private network route to the office and appropriate permissions. For each pair, choose separate peering facilities. A primary circuit can use a Local SKU where its gateway is eligible. A geographically diverse recovery circuit needs a SKU and peering location that reach that gateway. Set the office router's BGP policy to prefer its primary path to the matching workload aggregate. These physical properties require information from the carrier.
2. Edit `example-workloads.tfvars.json` and `example-connectivity.tfvars.json`. Replace all example IDs and the SSH public key. Reserve the chosen office and Azure CIDRs, including per-hub load balancer address `10.65.<hub-index>.4`. Supply regions that support the selected zone numbers and VM size. The connectivity deployer needs permission to join the workload VNets and use the circuit peerings.
3. Deploy the workload root into the workload subscription. Terraform creates `rg-<name>-workloads`. With the CLI in this directory and `ARM_SUBSCRIPTION_ID` set to the workload subscription, run `terraform -chdir=workload-spokes/terraform init`, then `terraform -chdir=workload-spokes/terraform plan -var-file=../../example-workloads.tfvars.json -out=workloads.tfplan` and apply the reviewed plan. For Bicep, create `rg-<name>-workloads`, then run `az deployment group what-if` and `az deployment group create` with `--subscription <workload-subscription> --resource-group rg-<name>-workloads --parameters workload-spokes/bicep/example.bicepparam`.
4. Deploy the connectivity root after workload provisioning. Use a separate Terraform state; set `ARM_SUBSCRIPTION_ID` to the connectivity subscription, run `terraform -chdir=terraform init`, then `terraform -chdir=terraform plan -var-file=../example-connectivity.tfvars.json -out=connectivity.tfplan` and apply the reviewed plan. For Bicep, provision `rg-<name>-connectivity`, then run the same group deployment commands with the connectivity subscription/resource group and `--parameters bicep/example.bicepparam`.

The routing owner can update connections independently of the workload owner. For removal, unlink the connectivity deployment before deleting workload VNets. VRF/carrier separation, approved egress policy, active appliance sessions, upstream DNS/package mirror reachability, regional platform availability and SLA objectives are deployment-specific. Existing established sessions may reconnect after an appliance fails.

## Verification

- The Terraform suites run separately from `terraform/` and `workload-spokes/terraform/`. Each uses `terraform init` and `terraform test` to exercise the full local graph. They check four hubs and eight dedicated circuits, growing from eight to twelve workload spokes, route labels, scoped next hops, identity, inspection policy and rejected inputs.
- `python tests/check_deployment.py --bicep <bicep>` evaluates both Bicep roots in distinct subscription contexts and matches the generated connections to the actual workload VNet resource IDs. It checks two spoke counts, the expansion-batch address boundary, primary/backup weighting and invalid input handling.
- `docker build -t massive-vwan-routing:local -f tests/Dockerfile tests` and `python tests/exercise_routes.py --openssl <openssl>` run a representative two-hub topology on unmasqueraded, disposable Docker wires with default routes removed. Real FRRouting eBGP peers establish primary and backup routes, withdraw the preferred peer and restore it. TLS requests validate return traffic and source addresses. nftables counters distinguish local and cross-hub spoke traffic from inspected office and Internet paths. No public test server or carrier circuit is involved.
- In Azure, verify effective routes, published aggregate advertisements, load balancer health and availability of new sessions through each inspector. Test a scheduled primary circuit withdrawal with the carrier, confirm that both directions still use the local inspection tier, and test a zonal appliance failure. Benchmark sustained throughput and flow counts, including circuit and NVA failover, against your own targets. [Virtual WAN routing](https://learn.microsoft.com/en-us/azure/virtual-wan/about-virtual-hub-routing)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2, westus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $158.30 | $4,815.08 | $57,780.96 |
| Including example usage | $158.76 | $4,828.88 | $57,946.56 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
