# CAF Assessment — Azure Web PubSub

**Last assessed:** 2026-10-02
**Pattern:** `web/azure-web-pubsub/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 2/4 checks |
| Operational Excellence | ⚠️ Partial | 3/5 checks |
| Performance Efficiency | ⚠️ Partial | 3/4 checks |

**Overall:** ⚠️ Partial — 13/24 total checks passed (~54%)

---

## Reliability

### ✅ Compliant
- Managed Azure Web PubSub service handles WebSocket connection scalability and high availability.
- Web PubSub Hub configured with event handler hooks for lifecycle management (`azurerm_web_pubsub_hub.default`).

### ❌ Gaps
- Single-region deployment without secondary disaster recovery instance or active-active failover.
- Availability zone redundancy (`sku` / zone availability) not explicitly enforced.
- Event handler URL points to a placeholder endpoint (`https://placeholder.azurewebsites.net`).

---

## Security

### ✅ Compliant
- System-assigned managed identity enabled on the Web PubSub instance (`identity { type = "SystemAssigned" }`).
- Anonymous connections disabled on the default hub (`anonymous_connections_enabled = false`).
- Diagnostic setting configured to monitor connectivity and messaging logs (`azurerm_monitor_diagnostic_setting.webpubsub`).

### ❌ Gaps
- Public network access is enabled (`public_network_access_enabled = true`); no private endpoints configured.
- Client TLS certificate authentication disabled (`tls_client_cert_enabled = false`).
- No customer-managed key (CMK) encryption enabled.
- Event handler authentication does not use Managed Identity (uses unauthenticated placeholder URL).

---

## Cost Optimization

### ✅ Compliant
- Parameterized SKU and unit capacity allow right-sizing for development and production workloads.
- Optional diagnostic settings enable cost control in sandbox environments (`count = var.log_analytics_workspace_id != "" ? 1 : 0`).

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold.
- No auto-scaling rules defined to adjust Web PubSub unit capacity based on active connection counts.

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings capture `ConnectivityLogs` and `MessagingLogs` for real-time troubleshooting.
- Modular Terraform layout (`webpubsub.tf`, `locals.tf`, `main.tf`, `variables.tf`, `outputs.tf`).
- Standard tagging scheme applied across resources.

### ❌ Gaps
- No Log Analytics workspace created directly in the module (relies on external workspace ID parameter).
- No automated synthetic health test configured for WebSocket endpoint latency.

---

## Performance Efficiency

### ✅ Compliant
- Native WebSocket protocol support enables sub-second bi-directional message dispatch.
- Capacity scaling supported from 1 to 100 units on Standard SKU.
- All performance metrics monitored via diagnostic settings (`AllMetrics`).

### ❌ Gaps
- Event handler lacks upstream retry policy and circuit breaker configuration.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | Public endpoint exposure | Disable public network access and provision `azurerm_private_endpoint` | [ ] |
| High | Placeholder event handler | Configure valid backend endpoint with Managed Identity authentication | [ ] |
| Medium | Customer-managed key encryption | Add Key Vault integration with customer-managed key support | [ ] |
| Low | Enable client certificates | Configure `tls_client_cert_enabled = true` for zero-trust environments | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~54% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

_Service configuration is split between `main.tf` and `webpubsub.tf`._
