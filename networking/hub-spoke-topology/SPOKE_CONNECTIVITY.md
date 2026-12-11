# Connect two spokes

Select two spokes by their logical names in `spokes`. The default topology creates the hub-to-spoke peerings. An optional connection adds either a direct pair of peerings or hub firewall transit. The selected mode applies to the two named VNets. The article also discusses VPN tunnels and Virtual Network Manager. [Virtual network connectivity options and spoke-to-spoke communication](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/virtual-network-peering)

| Setting | Path between the two workloads | Access |
| --- | --- | --- |
| Omitted | Hub peerings create no transitive peering between the spokes. | No pair-specific route or permission. |
| `direct` | Each VNet peers to the other. Azure propagates a system route for the remote VNet to both sides. A more-specific peering route takes precedence over the optional default route to the hub. | The peered VNets can communicate directly, subject to their NSGs and host policies. |
| `firewall` | Both workload subnets receive an explicit UDR for the remote VNet prefix with the hub firewall's private IP as next hop. Both hub peerings allow forwarded traffic. | The firewall permits the source workload subnet to initiate TCP/443 to the destination workload subnet. Replies follow the return UDR and the established firewall session. Other new flows fall through the firewall policy. |

## Configure the connection

For either Terraform root, add the following to the variables file. Select `direct` for direct peering. Firewall mode requires `enable_firewall = true`.

```hcl
spoke_connection = {
  source      = "app1"
  destination = "app2"
  mode        = "firewall"
}
```

For either Bicep root, set the `spokeConnection` parameter to the same three fields and ensure `enableFirewall` is true for firewall mode. A Bicep parameter file can use:

```bicep
param spokeConnection = {
  source: 'app1'
  destination: 'app2'
  mode: 'firewall'
}
```

Use nonoverlapping RFC1918 prefixes for the inspected workload subnets so the firewall preserves the source address for private destinations. Keep relevant NSGs and guest firewalls aligned with the intended direction. A third spoke receives its usual hub connectivity and default route when enabled. It receives no direct peering, specific return route or firewall permission from this connection.

## Verify the deployed routes

Use two test hosts on the selected workload subnets and a third on an unselected spoke. Run a private HTTPS endpoint with a known response on the destination. Confirm the endpoint and source reachability independently before testing denial. Inspect both workload NICs:

```bash
az network nic show-effective-route-table -g "$SOURCE_RG" -n "$SOURCE_NIC" -o table
az network nic show-effective-route-table -g "$TARGET_RG" -n "$TARGET_NIC" -o table
```

In direct mode, look for active virtual network peering routes to the other VNet on both NICs. In firewall mode, look for active user routes to the full remote VNet prefix, with the same hub firewall private IP on both hosts. Verify no more-specific inherited BGP or custom route diverts the traffic.

From the source workload, retrieve the HTTPS payload by its private DNS name and confirm the target logs the source private address. In firewall mode, also test a known listening port outside 443, a new HTTPS connection initiated from the destination and a request from the third spoke. Confirm the firewall allow or deny logs and the effective routes for each attempt. Actual BGP advertisements, NSG changes, asymmetric external paths and workload availability require the target deployment.

Switching modes changes live routes. Review the plan or what-if and stage the change within a maintenance window. Terraform tracks removal of the previous resources. Bicep incremental deployments can retain conditional peerings after switching modes or selecting a different pair. Remove the old, specifically named `direct-to-<spoke>` peerings from both former endpoints and verify effective routes before relying on isolation. Check for any independently managed peering or firewall policy that also grants access.

## Verify offline

From the repo root, run the Terraform full-plan checks and the Bicep topology tests. The Bicep comparisons exercise a third isolated spoke in each mode. They compare both directions, destination prefixes, firewall rules and attached routes. The test fixtures preserve the existing hub peering and BGP propagation settings.

```bash
python scripts/audit-terraform.py --root networking/hub-spoke-topology/terraform --root networking/hub-spoke-topology/AVM_Terraform --output hub-spoke-audit.json
python networking/hub-spoke-topology/bicep/tests/validate.py
python networking/hub-spoke-topology/AVM_Bicep/tests/validate.py
```
