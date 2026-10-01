# CAF Assessment — AI Foundry LLM Fine-Tuning

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/ai-foundry-llm-fine-tuning/`
**Source:** https://learn.microsoft.com/en-us/azure/ai-studio/concepts/fine-tuning-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 4/8 |
| Cost Optimization | ⚠️ Partial | 3/6 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 18/31 checks passed (~58%)

---

## Reliability

### ✅ Compliant
- Full AML workspace stack deployed (Key Vault, Storage with HNS, ACR, Application Insights)
- Key Vault with purge protection enabled
- Log Analytics workspace always deployed

### ❌ Gaps
- No VNet or private endpoints for ML workspace, ACR, Key Vault, OpenAI, or Storage
- ACR Basic SKU does not support private link — upgrade required for private networking
- No availability zone configuration or geo-redundant setup

---

## Security

### ✅ Compliant
- System-assigned managed identities on AML workspace and OpenAI account
- Key Vault with RBAC authorization and purge protection
- Storage TLS 1.2 enforced
- All 6 mandatory CAF tags present

### ❌ Gaps
- No VNet, NSG, or private endpoints — all resources publicly reachable
- ACR Basic SKU lacks private link support; fine-tuning images exposed publicly
- No diagnostic settings on OpenAI, Storage, ACR, or Key Vault (only AML workspace has diagnostics)
- No network ACL deny on OpenAI account

---

## Cost Optimization

### ✅ Compliant
- Standard SKU on OpenAI (no over-provisioned tier)
- Log Analytics on PerGB2018
- ACR Basic SKU for sandbox (cost-appropriate)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — critical for fine-tuning which incurs significant compute costs
- No compute quota limits or alert thresholds on AML fine-tuning runs
- No cost alert for expensive GPU compute during training jobs

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on AML workspace streaming to Log Analytics
- Application Insights wired to AML workspace
- All 6 CAF tags present
- Key Vault RBAC authorization mode (no legacy access policies)

### ❌ Gaps
- Diagnostic settings missing on OpenAI, Storage, ACR, and Key Vault

---

## Performance Efficiency

### ✅ Compliant
- AML workspace with HNS-enabled storage (Data Lake Gen2) for efficient data pipelines
- OpenAI model capacity variable-driven
- ACR for container image management

### ❌ Gaps
- No compute cluster defined in Terraform — fine-tuning compute not reproducibly provisioned
- No autoscale or scale-to-zero on compute resources
- ACR Basic SKU limits concurrent pulls during fine-tuning jobs (no geo-replication)

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80%/100% thresholds — especially critical for GPU fine-tuning compute costs |
| High | No network isolation | Add `azurerm_virtual_network`, subnets, and private endpoints for ML workspace, Storage, Key Vault, and OpenAI; upgrade ACR to Standard SKU |
| Medium | Missing diagnostics | Add `azurerm_monitor_diagnostic_setting` for OpenAI, Storage blob service, and Key Vault |
| Medium | No compute cluster | Add `azurerm_machine_learning_compute_cluster` with scale-to-zero in `main.tf` |
| Low | ACR Basic SKU | Upgrade to Standard SKU to enable private link and geo-replication support |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~58% | Initial assessment. Cost guardrails are most critical gap given expensive fine-tuning compute. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Fine-tuning LLMs incurs substantial GPU compute costs — budget alerts are more critical here than for inference-only patterns.
- ACR Basic SKU is a blocker for private networking; upgrade to Standard before production deployment.
- The AML workspace stack (Key Vault, Storage HNS, ACR, App Insights) is correctly assembled — networking and budget guardrails are the gaps.
