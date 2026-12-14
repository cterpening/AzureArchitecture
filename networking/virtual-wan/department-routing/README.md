# Department-specific Virtual WAN routing

One regional Standard Virtual WAN hub serves an operational technology (OT) department and an information technology (IT) department. OT's workload VNets peer only with its inspection VNet. The two IT workloads attach to the hub as well as peering with their own inspection VNet. This allows direct branch-to-IT routing while inspecting OT traffic and IT east-west traffic. The hub, four workload VNets, two transit VNets and two self-hosted inspection appliances are independent of the existing Virtual WAN starter. [Azure Architecture Center design](https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/performance-security-optimized-vwan)

| Flow | Path in each direction |
| --- | --- |
| Branch to OT workload | ExpressRoute private peering, hub default table, OT transit connection, OT NVA, workload |
| Branch to IT workload | ExpressRoute private peering, hub, IT workload |
| OT workload to another OT workload | OT NVA over the two peerings |
| IT workload to another IT workload | IT NVA over the two peerings |
| OT to IT | OT NVA, hub, IT workload |
| Internet egress | Source department's NVA, then its NAT gateway |

The default and performance tables both send the OT aggregate to the OT transit connection, which forwards that aggregate to the OT NVA's fixed private IP. Only the default table learns attached workload VNet prefixes. The branch connection advertises its real BGP prefixes to both tables. The IT workloads associate with the performance table. Their subnet routes steer IT east-west and Internet packets to the IT NVA. A more specific learned branch prefix goes directly through the hub. OT subnet tables disable BGP propagation and explicitly route private address space to the OT appliance, covering Azure's built-in RFC 1918 discard routes. The workload's own more-specific local routes still apply. Review the fixed, disjoint address ranges in [topology.json](topology.json) against branch advertisements before deployment.

Both appliances run the shipped cloud-init configuration on private Ubuntu 24.04 VMs. The Azure NIC and guest enable forwarding. The guest uses a default-deny forwarding policy, allows established traffic and new HTTP, HTTPS and diagnostic ICMP, and passes allowed forwarding traffic through Suricata's inline NFQUEUE. There is no queue bypass when inspection is unavailable. Its example signature drops the benign HTTP acceptance URI `/inspection-check`. HTTPS application payloads stay encrypted. Supply and maintain a reviewed enterprise signature set for real workloads. The appliances preserve private source addresses through the department paths and masquerade Internet-bound traffic before their separate NAT gateways. Each appliance writes Suricata events to `/var/log/suricata/eve.json`. NIC metrics go to Log Analytics. [Suricata inline inspection](https://docs.suricata.io/en/suricata-7.0.14/ips/setting-up-ipsinline-for-linux.html)

## Deploy

Use an empty, dedicated deployment. Bicep configures the new hub's default route table, and Terraform adds its aggregate route to that table. Use one deployment language per environment. Supply an SSH **public** key and select an Azure region with the required VM capacity. Both appliance subnets need NAT egress during cloud-init to install Ubuntu packages. Each workload subnet is ready for your test host or application. No public inbound address is assigned to an NVA or workload.

```bash
terraform -chdir=terraform init
terraform -chdir=terraform apply -var="name=$PREFIX" -var="location=$LOCATION" -var="ssh_public_key=$(cat "$SSH_PUBLIC_KEY_FILE")"

# Equivalent Bicep entry point using an existing empty resource group.
az deployment group create -g "$RG" -n departments -f bicep/main.bicep \
  -p name="$PREFIX" location="$LOCATION" sshPublicKey="$(cat "$SSH_PUBLIC_KEY_FILE")"
```

For a real branch, add `branch_peering_id` or `branchPeeringId` with the full ARM ID of a same-subscription ExpressRoute circuit's provisioned `AzurePrivatePeering`. The optional stage creates a hub ExpressRoute gateway and connects it to that peering. The operator and carrier own the circuit, customer-edge BGP, advertisements and physical connectivity. A deployment without that input supports the VNet-to-VNet paths. The design ships one NVA per department. If an appliance stops, the department's inspected flows stop. Production deployment requires redundant NVAs, stable frontend next hops, tested return paths and capacity appropriate for the workload. A second region needs its own routing design, especially for direct IT-to-IT cross-region traffic. [Virtual WAN hub routing](https://learn.microsoft.com/en-us/azure/virtual-wan/about-virtual-hub-routing)

## Verify

1. Confirm cloud-init completion and the `department-ips` systemd unit on both appliances. Check `nft list ruleset`, the NIC forwarding settings, its static IP and active routes. Keep the workload subnets separate from the appliance subnet.
2. Place private test endpoints in the exported workload subnets. From each workload NIC, record its effective route table. Inspect both hub tables and the branch's advertised and learned prefixes. In an isolated deployment, use a disposable branch and VNet HTTP service with a benign `/inspection-check` path and separate TCP port 8081.
3. Request a normal object from the branch in both departments, then between two IT workloads. Check both return directions. The acceptance URI and TCP/8081 should be blocked on inspected paths. They should reach a permissive disposable endpoint via direct branch-to-IT routing. Correlate a blocked request with Suricata signature 1000001.
4. Measure round-trip and application latency at representative loads from the actual branch. Collect packet counts, inspection throughput and source addresses for both departments. Carrier BGP, managed hub forwarding, effective Azure latency, VM bootstrapping, throughput and failover require the deployed resources.

From the repository root, run the static graph and real-provider mock checks. For packet-level verification, install PyYAML, build the Ubuntu test image and run the Docker option. Its unmasqueraded bridges connect a branch router, hub, spokes and two NFQUEUE processes according to the evaluated Bicep route paths. The fixture removes guest default routes, runs real requests and times each route. Those measurements describe the local Docker host. The test uses network administration capability only on its disposable containers and removes them and their temporary networks on exit.

```bash
python scripts/audit-terraform.py --root networking/virtual-wan/department-routing/terraform --output dept-audit.json
python networking/virtual-wan/department-routing/tests/check_routes.py
docker build -t department-routing-nva:local networking/virtual-wan/department-routing/tests
python networking/virtual-wan/department-routing/tests/check_routes.py --packet-test
```

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $13.01 | $395.66 | $4,747.92 |
| Including example usage | $13.47 | $409.62 | $4,915.44 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
