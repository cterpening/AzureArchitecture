# CAF Assessment — Azure AI Foundry

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/azure-ai-foundry/`
**Source:** https://learn.microsoft.com/en-us/azure/ai-studio/what-is-ai-studio
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 4/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ⚠️ Partial | 4/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 17/30 checks passed (~57%)

---

## Reliability

### ✅ Compliant
- Full supporting stack (Storage, Key Vault, Application Insights, Log Analytics)
- System-assigned managed identities on Hub and Project via ARM template
- Diagnostic settings on Storage transactions

### ❌ Gaps
- No VNet or private endpoints for any resource
- Hardcoded dummy tenant ID in Key Vault resource (`00000000-0000-0000-0000-000000000000`) — will fail in production if not overridden
- No availability zone or multi-region deployment

---

## Security

### ✅ Compliant
- System-assigned identities on Foundry Hub and Project (via ARM template)
- User-assigned managed identity created
- Storage diagnostic settings present
- All 6 mandatory CAF tags present

### ❌ Gaps
- No VNet, NSG, or private endpoints — all resources publicly accessible
- Hardcoded dummy tenant ID in Key Vault — misconfiguration risk
- Diagnostic settings only on Storage; Key Vault and AI Hub have no diagnostic routing
- ARM template deployment as workaround for Foundry preview features — state drift risk
- No network ACL deny on Storage account

---

## Cost Optimization

### ✅ Compliant
- Storage uses Standard LRS (cost-appropriate for sandbox)
- Log Analytics on PerGB2018
- No over-provisioned tiers

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No cost monitoring for AI Hub model usage or API calls

---

## Operational Excellence

### ✅ Compliant
- Log Analytics workspace always deployed
- All 6 CAF tags present
- Application Insights wired to Foundry workspace

### ❌ Gaps
- ARM template deployment for Hub/Project creates state management risk — resources not directly managed by Terraform state
- Diagnostic settings only on Storage; Key Vault and AI Hub not covered
- Hardcoded dummy tenant ID is an operational risk

---

## Performance Efficiency

### ✅ Compliant
- Foundry Hub and Project architecture enables shared model deployment
- Application Insights for runtime telemetry

### ❌ Gaps
- No compute cluster or endpoint configuration
- No throughput or latency monitoring
- ARM template approach limits Terraform lifecycle management (no `terraform plan` visibility into Hub/Project changes)

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Hardcoded dummy tenant ID | Replace `00000000-0000-0000-0000-000000000000` with `data.azurerm_client_config.current.tenant_id` in Key Vault resource |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No network isolation | Add VNet, subnets, and private endpoints for Storage and Key Vault |
| Medium | Missing diagnostics | Add `azurerm_monitor_diagnostic_setting` for Key Vault; add Hub diagnostic once native Terraform resource stabilises |
| Low | ARM template drift risk | Track as technical debt; replace ARM deployment with native `azurerm_machine_learning_workspace` Hub resource when GA |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~57% | Initial assessment. ARM template workaround noted as technical debt; tenant ID bug is the most urgent fix. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The hardcoded dummy tenant ID in Key Vault is a latent bug — it will prevent Key Vault from functioning correctly in any real tenant unless explicitly overridden as a variable.
- The ARM template deployment for Foundry Hub/Project is an acknowledged workaround for preview API surface — this is a provider limitation, not an architectural flaw.
- Replace `data.azurerm_client_config.current.tenant_id` usage in Key Vault to fix the tenant ID issue immediately.
