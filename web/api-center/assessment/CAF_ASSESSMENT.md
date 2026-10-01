# CAF Assessment — API Center

**Last assessed:** 2026-10-02
**Pattern:** `web/api-center/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ⚠️ Partial | 3/5 checks |
| Performance Efficiency | ⚠️ Partial | 2/4 checks |

**Overall:** ⚠️ Partial — 11/24 total checks passed (~46%)

---

## Reliability

### ✅ Compliant
- Resource group isolation with standardized naming and tagged lifecycle (`azurerm_resource_group.main`).
- API Management service provisioning configured with system-assigned identity and regional deployment (`azurerm_api_management.main`).

### ❌ Gaps
- No multi-region deployment or secondary location replication for APIM or API Center metadata.
- Default APIM SKU (`Developer_1`) lacks an SLA; production requires `StandardV2` or `Premium` tiers.
- No health probe or availability test monitoring configured for API gateway endpoints.

---

## Security

### ✅ Compliant
- System-assigned managed identity configured on API Management (`identity { type = "SystemAssigned" }`).
- System-assigned identity provisioned for API Center ARM template deployment (`azurerm_resource_group_template_deployment.api_center`).
- Diagnostics capture API Management gateway access logs (`GatewayLogs`).

### ❌ Gaps
- No private endpoints configured for API Management or API Center; services are exposed to the public internet.
- No customer-managed key (CMK) encryption enabled for APIM or API Center data plane.
- No minimum TLS version explicitly enforced on custom domains or gateway configuration.

---

## Cost Optimization

### ✅ Compliant
- Developer SKU default allows cost-effective development/evaluation workloads (`Developer_1`).

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold.
- No auto-scaling configured for production APIM instances.
- No automated lifecycle or cleanup policy for unused API catalog versions.

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings routed to centralized Log Analytics workspace (`azurerm_monitor_diagnostic_setting.apim_diag`).
- Comprehensive tagging schema defined and merged with environment and owner metadata (`local.common_tags`).
- Infrastructure managed declaratively using Terraform and ARM template deployment for API Center.

### ❌ Gaps
- API Center provisioned via raw ARM JSON template (`azurerm_resource_group_template_deployment`) rather than native provider resource.
- No automated API linting or OpenAPI validation pipeline integrated into deployment.

---

## Performance Efficiency

### ✅ Compliant
- Dedicated Log Analytics workspace captures metrics for performance monitoring (`AllMetrics`).
- Configurable APIM SKU parameter allows sizing adjustments across environments (`var.apim_sku`).

### ❌ Gaps
- Developer tier does not support multi-unit scale out or multi-region caching.
- No Redis cache or external caching policy provisioned for API Management response caching.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | Public endpoint exposure | Configure virtual network integration or private endpoints for APIM | [ ] |
| High | Single-region Developer SKU | Support `StandardV2_1` or `Premium` multi-region SKU in production | [ ] |
| Medium | Customer-managed encryption | Add Key Vault integration with CMK encryption for APIM | [ ] |
| Low | Template deployment coupling | Migrate ARM template to native AzureRM provider resource when available | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~46% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

_Azure API Center (`Microsoft.ApiCenter/services`) is provisioned via `azurerm_resource_group_template_deployment` due to provider 3.x resource availability._
