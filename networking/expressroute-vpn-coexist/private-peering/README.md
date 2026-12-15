# Connect an on-premises network through ExpressRoute private peering

This companion orders a Standard metered provider circuit, configures redundant IPv4 private peering and attaches the circuit to an ExpressRoute gateway. Supply the gateway from the [coexistence starter](../README.md) with `enable_expressroute` or `enableExpressRoute` enabled, or select an existing ExpressRoute gateway. The gateway and circuit must share a subscription and support the selected regional connectivity. [Architecture Center design](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/expressroute-private-peering-connectivity)

## Order and activate

1. Agree the service provider, peering site and bandwidth with your carrier. Check the combination with `az network express-route list-service-providers`. Choose the circuit resource group and a Log Analytics workspace. The circuit uses the resource group's Azure region for its metadata. The peering site identifies the carrier handoff. Ordering the circuit creates billable infrastructure. Confirm whether you or the carrier manages the BGP peering before activating it.

2. Choose a language and use it throughout. The Terraform root takes `resource_group_name`, `circuit_name`, `service_provider_name`, `peering_location`, `bandwidth_mbps` and `log_analytics_workspace_id`. Set these in a private variables file. For Bicep the resource group is the deployment scope and the matching parameters are `circuitName`, `serviceProviderName`, `peeringLocation`, `bandwidthMbps` and `logAnalyticsWorkspaceId`. Leave the optional private peering object absent for the first deployment. From this directory:

   ```bash
   terraform -chdir=terraform init
   terraform -chdir=terraform plan -var-file="$ORDER_TFVARS" -out=order.tfplan
   terraform -chdir=terraform apply order.tfplan
   ```

   ```bash
   az deployment group create -g "$CIRCUIT_RG" -n er-private --template-file bicep/main.bicep --parameters "@$PARAMETERS_JSON"
   ```

3. Provide the circuit's service key to the contracted carrier through its approved private channel. Obtain the key from the circuit overview in Azure. Keep Terraform state access restricted. Check that Azure reports `Enabled` and the carrier reports `Provisioned` before activating the peering. The Terraform root enforces the carrier state. Bicep uses this live preflight and the Azure peering API.

   ```bash
   az network express-route show -g "$CIRCUIT_RG" -n "$CIRCUIT" \
     --query '{circuit:circuitProvisioningState,carrier:serviceProviderProvisioningState}' -o table
   az network vnet-gateway show -g "$GW_RG" -n "$GATEWAY" --query '{type:gatewayType,location:location}' -o table
   ```

4. Agree a VLAN, customer ASN and unused IPv4 `/29` for the CE-to-Microsoft links. Exclude overlap with connected VNets, advertised networks and any other peering. Add the following object to the existing inputs with values assigned by the network owner. In Bicep use the corresponding `privatePeering` object with `gatewayResourceGroup`, `gatewayName`, `gatewayLocation`, `customerAsn`, `vlanId` and `interfaceCidr`. Use the gateway's actual Azure region for `gatewayLocation`. Review the Terraform plan or Bicep what-if, then apply the complete configuration.

   ```hcl
   private_peering = {
     gateway_resource_group = "network"
     gateway_name           = "ergw-example"
     customer_asn           = 65012
     vlan_id                = 211
     interface_cidr         = "172.20.10.8/29"
   }
   ```

   In this example the primary link uses `172.20.10.8/30` with customer `.9` and Microsoft `.10`. The secondary uses `172.20.10.12/30` with customer `.13` and Microsoft `.14`. Configure both customer router interfaces and both BGP sessions to Microsoft AS12076, accepting and advertising only the agreed prefixes. The gateway learns on-premises prefixes through the circuit. [ExpressRoute routing requirements](https://learn.microsoft.com/en-us/azure/expressroute/expressroute-routing)

## Verify the route in both directions

Run these read-only checks on an activated circuit. Confirm both sessions exchange prefixes, the Azure VNet route reaches both customer routers and the authorized on-premises prefix appears on both Azure paths. On a representative Azure workload NIC, inspect the effective route to the on-premises destination. Its next hop should be the virtual network gateway.

```bash
for link in primary secondary; do
  az network express-route list-route-tables-summary -g "$CIRCUIT_RG" -n "$CIRCUIT" --peering-name AzurePrivatePeering --path "$link"
  az network express-route list-route-tables -g "$CIRCUIT_RG" -n "$CIRCUIT" --peering-name AzurePrivatePeering --path "$link"
done
az network nic show-effective-route-table -g "$WORKLOAD_RG" -n "$WORKLOAD_NIC" -o table
```

Send HTTPS requests to an approved private service in each direction. During a carrier-approved maintenance window, withdraw one test BGP session, confirm the other still carries the test prefix and repeat the requests. Restore the session and verify both route tables. `PeeringRouteLog` in `AzureDiagnostics` records route changes. Use the circuit's `BgpAvailability` metric by peer alongside application observations. The deployment principal and operators use Azure RBAC. The circuit, peering and connection expose no workload identity. [Connectivity verification](https://learn.microsoft.com/en-us/troubleshoot/azure/expressroute/expressroute-troubleshooting-expressroute-overview) · [Circuit logs](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/supported-logs/microsoft-network-expressroutecircuits-logs)

Keep the activated inputs on subsequent deployments. Removing the Terraform peering input schedules the connection and peering for deletion. Azure incremental Bicep deployment can retain previously created conditional resources. For decommissioning, coordinate detachment, peering removal and carrier deprovisioning before deleting the circuit.

## Verify offline

From the repository root:

```bash
python scripts/audit-terraform.py --root networking/expressroute-vpn-coexist/private-peering/terraform --output er-audit.json
python networking/expressroute-vpn-coexist/private-peering/tests/check_peering.py --bicep bicep
```

The Terraform plans mock the carrier readiness state and the existing gateway. Both suites check ordering and activation separately, including the derived `/30` links and circuit-to-gateway binding. Carrier provisioning, session convergence, routes and failover require access to the network.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity only · Zone 1 only (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $4.77 | $145.00 | $1,740.00 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
