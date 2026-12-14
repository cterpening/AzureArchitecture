# Two-tier Linux VM workload

An internal HTTPS listener on Application Gateway WAF v2 sends requests to front-end VMs. The front end reaches the API through a private Standard Load Balancer and verifies its certificate. Each tier uses a separate Flexible scale set, subnet, identity and certificate. The API records a per-instance access journal on a Premium ZRS data disk. An application that needs shared transactional state must supply its own data service.

| Setting | Standalone | Workload landing zone |
| --- | --- | --- |
| Outbound traffic | NAT gateway on both workload subnets | A default route on each workload subnet points to the hub firewall |
| DNS and peering | Azure-provided DNS | Platform DNS servers and workload-to-hub peering |
| Diagnostics | Workload Log Analytics workspace | The nominated platform workspace |
| Governance | Workload subscription | Read-only acceptance check for inherited Allowed locations policy and actual compliance of both scale sets |

The reference designs describe a public application and support private applications. This example implements the private ingress variant. The gateway has a standard public IP allocation for its infrastructure. Only the private frontend has a listener. The client CIDR may reach HTTPS there. The front-end and API subnets permit traffic from the preceding tier. The API subnet also accepts Azure Load Balancer health probes. [VM baseline architecture](https://learn.microsoft.com/en-us/azure/architecture/virtual-machines/baseline) · [VM baseline in a landing zone](https://learn.microsoft.com/en-us/azure/architecture/virtual-machines/baseline-landing-zone)

## Prepare the workload

1. Run [the guest installer](guest/install.sh) when building your generalized Linux images. Supply Python 3, venv, cloud-init, systemd and Azure SCSI LUN device links. Publish two explicit Compute Gallery image version IDs in the target region. The same guest program reads its assigned tier at provisioning.
2. Supply three exportable, password-free PFX secrets in an RBAC-enabled Key Vault. Set the listener, front-end and API hostnames to names on the corresponding certificates. Supply the trusted internal CA as base64-encoded DER. Each managed identity receives Key Vault Secrets User on its designated secret. Guests load the current certificate on service start. Roll a guest restart across zones after renewal. Ensure gateway and guest network access to the vault.
3. Replace values in [the example profile](profile.example.json), including the SSH public key and IP plan. The listener and API frontend static addresses must be free in their indicated subnets. Choose a VM SKU, zones, Premium ZRS disk support and sufficient quotas for the region. Configure your client resolver to return the gateway private IP for the listener name.
4. For the landing-zone mode, supply [the platform profile](platform.example.json). The platform owner confirms subnet routing, firewall allow rules, DNS reachability and permissions to send diagnostics. The workload deployment creates its half of the peering. In the hub resource group the network owner can use [the reciprocal peering template](platform/hub-peering.bicep), or adopt an existing equivalent connection through the platform’s normal process.

Terraform creates the workload resource group in `profile.workloadSubscription`. From the companion directory, use a local `terraform/workload.auto.tfvars.json` object containing `profile` and, for the landing-zone mode, `platform`. Run `terraform -chdir=terraform init` and `terraform -chdir=terraform plan`. Bicep targets a resource group in the same subscription. A parameter file beside the example JSON can use `using './bicep/main.bicep'`, `param profile = loadJsonContent('./profile.json')` and an optional `param platform = loadJsonContent('./platform.json')`. Both entry points use [the common network and VM template](tiers.json).

## Verify the paths

Run `terraform -chdir=terraform test` after initialization. Run `python tests/check_graph.py --bicep bicep` to evaluate both resource graphs and refusal cases. Run `python tests/test_bindings.py` for the effective policy and peering fixtures.

With Docker available, install the Python `cryptography` package and run `python tests/traffic.py`. It starts the shipped guest code on isolated networks and checks HTTPS through NGINX, the front end and a transparent TCP load balancer. A client cannot connect directly to either VM tier. The API’s journal advances after its container restarts.

In the target landing zone, run `python platform/verify.py profile.json platform.json --resource-group <workload-rg>` with read access to the two VNets, policy assignments and Azure Policy compliance states. The command checks both peering directions and requires a current compliant record for each scale set under the specified built-in Allowed locations assignment. Allow time for policy evaluation. From an authorized client, request `https://<listener-host>/status` and check the gateway diagnostics, healthy backend instances and private route after draining a zone. A target deployment is needed to verify identity propagation, image boot and mounting, effective Azure routing, actual zone recovery and WAF behavior.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $30.80 | $936.82 | $11,241.84 |
| Including example usage | $31.25 | $950.62 | $11,407.44 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
