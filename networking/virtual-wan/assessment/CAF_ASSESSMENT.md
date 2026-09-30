# CAF Assessment — Virtual WAN Hub-Spoke

**Last assessed:** 2026-09-30
**Pattern:** `networking/virtual-wan/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/networking/hub-spoke-vwan-architecture

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 3/6 | ✅ 5/6 |
| Security | ⚠️ Partial 4/7 | ✅ 6/7 |
| Cost Optimization | ⚠️ Partial 2/5 | ✅ 4/5 |
| Operational Excellence | ✅ 5/6 | ✅ 6/6 |
| Performance Efficiency | ✅ 3/4 | ✅ 4/4 |

**Sandbox score:** ~63% — managed transit backbone deployed, but no traffic inspection, no branch connections, no spoke subnets
**Production score (hardening applied):** ~83% — strong after adding Firewall + Routing Intent and VPN/ER connections

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `enable_expressroute_gateway` | `false` | Deploys ER Gateway in the hub | Requires active ER circuit; expensive without one (~$110+/month) |

---

## Reliability

### ✅ Compliant
- Virtual WAN Standard tier — supports zone-redundant gateways and multi-hub topologies
- VPN Gateway always deployed — site-to-site connectivity available on demand
- Two spoke VNets connected via hub connections — deterministic transit routing through managed fabric
- Log Analytics workspace + diagnostic setting on Virtual Hub — routing events captured

### ❌ Gaps
- No zone-redundancy configuration for VPN Gateway (`scale_units` not set above 1) — a gateway scale unit upgrade is needed for production SLA. **Set `scale_units = 2` or higher for HA.**
- No secondary Virtual Hub in a paired region — regional failure brings down all hub routing. **Add a second hub in a paired region for multi-region scenarios.**
- Spoke VNets have no subnets — workloads cannot be deployed. **Add `azurerm_subnet` blocks and workload resources.**

---

## Security

### ✅ Compliant
- All 6 CAF tags present in `locals.tf` (`Environment`, `Workload`, `ManagedBy="Terraform"`, `Owner`, `CostCenter`, `DataClassification="Internal"`)
- User-assigned managed identity deployed — available for workload RBAC bindings
- Spoke isolation enforced by vWAN routing fabric — no direct spoke-to-spoke traffic without hub transit
- Diagnostic logs on Virtual Hub capturing routing and gateway events
- `DataClassification = "Internal"` — appropriate for network infrastructure (no data stored)

### ❌ Gaps
- No Azure Firewall or Routing Intent — spoke egress and east-west traffic is uninspected. **Add `azurerm_firewall` in the hub and `azurerm_virtual_hub_routing_intent` for inline inspection.**
- No NSGs on spoke subnets — once workload subnets are created, they have no subnet-level controls. **Add NSGs when spoke subnets are defined.**
- No Private DNS zones — name resolution for spoke workloads using private endpoints is unresolved. **Add `azurerm_private_dns_zone` and link to spoke VNets.**

---

## Cost Optimization

### ✅ Compliant
- `enable_expressroute_gateway = false` default — avoids ER Gateway cost without an active circuit
- All resources tagged with `CostCenter` — cost allocation is traceable

### ❌ Gaps
- VPN Gateway is always deployed regardless of need — adds ~$140–280/month even when no VPN connections exist. **Document this in README and consider a `enable_vpn_gateway` flag for dev/test environments.**
- No budget alert. **Add `azurerm_consumption_budget_resource_group`.**
- Virtual Hub charges ~$900/month for the hub infrastructure alone — README cost section present but no alert.

---

## Operational Excellence

### ✅ Compliant
- Clean separation of concerns: `main.tf`, `variables.tf`, `locals.tf`, `outputs.tf`
- All 6 CAF tags via `locals.tf` — consistent tagging across all resources
- Managed identity deployed and outputs exported
- Log Analytics + diagnostic setting on Virtual Hub
- Outputs expose hub ID, WAN ID, VPN gateway ID, spoke VNet IDs — ready for downstream consumers
- `enable_expressroute_gateway` flag avoids unnecessary resources without code changes

### ❌ Gaps
- No `terraform.tfvars.example` file. **Add example values file to speed up onboarding.**

---

## Performance Efficiency

### ✅ Compliant
- Virtual WAN Standard tier — supports up to 50 Gbps aggregate throughput per hub
- VPN Gateway scale_units defaults to 1 (0.5 Gbps) — sufficient for sandbox; see Reliability gap for production
- Any-to-any transit through Microsoft backbone — low-latency between spokes

### ❌ Gaps
- `scale_units = 1` may be insufficient for high-bandwidth VPN workloads. **Parameterise `vpn_gateway_scale_units` and set to 2+ for production.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No traffic inspection | Add `azurerm_firewall` + `azurerm_virtual_hub_routing_intent` | [ ] |
| High | Spoke VNets have no subnets | Add workload subnet definitions after IP design | [ ] |
| Medium | VPN Gateway always deployed | Add `enable_vpn_gateway` flag for dev/test cost savings | [ ] |
| Medium | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | No zone-redundant VPN GW config | Set `scale_units >= 2` for production | [ ] |
| Low | No NSGs on spoke subnets | Add when workload subnets are defined | [ ] |
| Low | No tfvars example | Add `terraform.tfvars.example` | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-09-30 | IBM Bob | ~63% / ~83% | Initial assessment against deployed Terraform |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes
- The primary gaps are operational (no traffic inspection, no spoke subnets) rather than architectural — the managed transit backbone is correctly structured
- VPN Gateway cost is the most significant sandbox concern — it runs continuously even without connections
- `DataClassification = "Internal"` is correct — no user data is stored in network infrastructure resources
