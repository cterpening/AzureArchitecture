# CAF Assessment — ExpressRoute + VPN Gateway Coexistence

**Last assessed:** 2026-09-30
**Pattern:** `networking/expressroute-vpn-coexist/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/expressroute-vpn-failover

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 3/6 | ✅ 5/6 |
| Security | ⚠️ Partial 4/7 | ✅ 6/7 |
| Cost Optimization | ✅ 4/5 | ✅ 5/5 |
| Operational Excellence | ✅ 5/6 | ✅ 6/6 |
| Performance Efficiency | ⚠️ Partial 2/4 | ✅ 3/4 |

**Sandbox score:** ~64% — correct gateway coexistence architecture, but no HA, no BGP, insecure PSK default
**Production score (hardening applied):** ~83% — strong after enabling active-active, BGP, and secure key management

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `enable_expressroute` | `false` | Deploys ER Gateway + public IP | Requires active ER circuit; expensive without one |

---

## Reliability

### ✅ Compliant
- VpnGw2 SKU — meets coexistence requirement and provides adequate throughput
- Shared GatewaySubnet correctly sized at /27 — supports both gateways
- VPN connection deployed with on-premises local gateway — failover path exists
- Log Analytics + diagnostic setting on VPN Gateway — tunnel events captured

### ❌ Gaps
- No active-active VPN Gateway (`active_active = false`) — single Azure-side endpoint; gateway failure interrupts VPN failover. **Set `active_active = true` with two PIPs for production.**
- No BGP (`enable_bgp = false`) — static routes only; dynamic failover routing not supported. **Enable BGP with private ASN for automatic route failover.**
- ExpressRoute connection not deployed — ER coexistence path requires external circuit and `azurerm_express_route_circuit_connection`.

---

## Security

### ✅ Compliant
- All 6 CAF tags in `locals.tf` (`Environment`, `Workload`, `ManagedBy="Terraform"`, `Owner`, `CostCenter`, `DataClassification="Internal"`)
- `shared_key` marked `sensitive = true` — masked in plan output and state display
- User-assigned managed identity deployed
- Diagnostic logs on VPN Gateway — IKE negotiations and tunnel events logged
- Standard SKU public IPs — DDoS-aware, zone-attachable

### ❌ Gaps
- `shared_key` default is `"change-me-before-deploy"` — if applied without override, an insecure key is used. **Add a `validation` block or remove the default entirely to force explicit supply.**
- No NSGs on workload subnets (none exist yet) — add when application subnets are defined.
- No Azure Key Vault for PSK storage — shared key is in tfstate. **Store PSK in Key Vault and reference with `data.azurerm_key_vault_secret`.**

---

## Cost Optimization

### ✅ Compliant
- `enable_expressroute = false` default — avoids ER Gateway cost without active circuit
- VPN Gateway (VpnGw2) is the only always-on gateway resource — predictable spend
- All resources tagged with `CostCenter` — cost allocation traceable
- Public IPs are Static Standard — no wasted Allocated/Dynamic cost mismatches

### ❌ Gaps
- No budget alert. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- Clean file separation: `main.tf`, `variables.tf`, `locals.tf`, `outputs.tf`
- All 6 CAF tags via `locals.tf`
- Outputs expose gateway IDs, public IPs, and connection ID — ready for downstream consumers
- `enable_expressroute` flag avoids code changes to add ER capability
- Diagnostic logs deployed — VPN tunnel events observable in Log Analytics

### ❌ Gaps
- No `terraform.tfvars.example`. **Add example values file.**

---

## Performance Efficiency

### ✅ Compliant
- VpnGw2 provides 1.25 Gbps aggregate S2S throughput — appropriate for typical branch connectivity
- Standard SKU ExpressRoute Gateway supports up to 2 Gbps

### ❌ Gaps
- Single-tunnel VPN (`active_active = false`) — throughput bounded by one tunnel. **Enable active-active for aggregate bandwidth.**
- Gateway SKUs are hardcoded — no variable to upgrade to VpnGw3/HighPerf ER. **Parameterise gateway SKUs.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | Insecure PSK default | Remove default or add validation block; store in Key Vault | [ ] |
| High | No active-active VPN GW | Set `active_active = true` with second PIP | [ ] |
| Medium | BGP disabled | Enable BGP with private ASN for dynamic failover routing | [ ] |
| Medium | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Low | Gateway SKUs hardcoded | Parameterise `vpn_gateway_sku` and `er_gateway_sku` | [ ] |
| Low | No tfvars example | Add `terraform.tfvars.example` | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-09-30 | IBM Bob | ~64% / ~83% | Initial assessment |

_Add a new row each time the assessment is updated. Do not edit previous rows._
