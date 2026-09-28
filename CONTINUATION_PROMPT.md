# AzureSandbox Continuation Prompt

## Goal
Continue adding Azure Architecture Center IaC patterns (Terraform + Bicep) to `C:\src\AzureSandbox`, working through as many reference architectures as possible. The ultimate goal is to capture all major Azure Architecture Center patterns, then refine them later.

## Instructions

- **Commit + push after EACH individual pattern** — never batched
- Run without user interaction
- Each pattern needs: Terraform (`fmt` + `init` + `validate`), Bicep (`az bicep build`), `README.md`, `ARCHITECTURE.md`, catalog entry in `catalog/azure-architecture-catalog.yaml`, row in root `README.md`, `IMPLEMENTATION_LOG.md` update, then individual `git commit` + `git push`
- Follow CAF: all 6 mandatory tags (`Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`), CAF naming, managed identity, diagnostic settings
- Git push exit code 1 with `detect-secrets-stream` is **normal** — push succeeded if `main -> main` appears

## Discoveries / Known Gotchas

**Provider 3.x constraints:**
- `azurerm_eventhub_namespace kafka_enabled` removed — Standard always has Kafka
- `azurerm_redis_cache redis_version` valid: `"4"` or `"6"` only (not `"7"`)
- `azurerm_redis_cache enable_non_ssl_port` deprecated — remove it
- `azurerm_eventhub_namespace_schema_group schema_type` valid: `"Avro"` or `"Unknown"` only
- `azurerm_mssql_database` Hyperscale SKU: `HS_Gen5_2` (not `"Hyperscale"`)
- `azurerm_mssql_server` AAD-only auth: add `azuread_authentication_only = true`
- `azurerm_api_center` doesn't exist in 3.x — use `azurerm_resource_group_template_deployment`
- `azurerm_recovery_services_vault` provider `features` block: only `prevent_recovery_services_vault_destroy` is valid (NOT `recover_soft_deleted_backup_items_on_destroy`)
- `azurerm_dashboard_grafana` subscription-scope RBAC in Bicep requires `targetScope='subscription'` — document as post-deploy CLI step instead
- `azurerm_eventgrid_namespace` and related resources NOT in 3.x — use `azurerm_resource_group_template_deployment`
- `azurerm_spring_cloud_service` provider `recovery_services` block → correct spelling is `recovery_service` (singular, no `vm_to_vm_replication_enabled` arg) → use `features {}` empty block
- `azurerm_search_service` identity block does NOT support `identity_ids` in 3.x — use `type = "SystemAssigned"` only
- `azurerm_mariadb_server` is deprecated in 3.x (retires Sept 2025) — acceptable for the pattern, warns during validate
- Terraform variable blocks do NOT support semicolons for inline one-liners — always use multiline HCL

**Bicep constraints:**
- Inline object shorthand `{ key: 'val'; key2: 'val2' }` causes BCP236 — always multiline
- `depends_on` → `dependsOn` (capital N) inside resource body
- Subscription-scope role assignments require `targetScope = 'subscription'` with module for RG resources
- `environment()` must be `az.environment()` inside resource bodies
- BCP037/BCP081/BCP318/BCP036/BCP334 warnings are non-blocking
- In Bicep `take()` function string literals: do NOT use backslash escaping; use `'-'` and `''` directly
- In Bicep strings, `${}` IS parsed as interpolation even in single-quoted strings — use `'+'` to concatenate MQTT-style topic strings instead of literal `${...}`
- Bicep param declarations with inline decorators + body on same line (e.g., `@description('x') param foo string = 'y'`) cause BCP019 errors — always use separate lines

**Other:**
- `az bicep build` version warning exits code 1 but is not an error — check ARM JSON was produced

## Accomplished

### Last commit
`a2292c0` — `feat: add pattern #140 — Azure Bot Service (ai-ml/azure-bot-service)`

### All Patterns #1–#140 — ALL COMMITTED + PUSHED

| Range | Status |
|---|---|
| #1–#79 | ✅ committed (prior sessions) |
| #80–#101 | ✅ committed (prior sessions) |
| #102–#121 | ✅ committed (prior session, last = `ba846f7`) |
| #122–#130 | ✅ committed (prior session, last = `3229dd3`) |
| #131 | ✅ `31e06fa` Azure Web PubSub |
| #132 | ✅ `2500938` Azure API Management Consumption SKU |
| #133 | ✅ `a13379e` Azure Functions Durable (Fan-out/Fan-in) |
| #134 | ✅ `5e90f34` Azure Logic Apps Standard (VNet Integrated) |
| #135 | ✅ `c1efce3` Azure Cosmos DB for NoSQL Serverless |
| #136 | ✅ `beff3a8` Azure Database for MariaDB |
| #137 | ✅ `cc0b592` Azure IoT Central Application |
| #138 | ✅ `1fd42c8` Azure Maps |
| #139 | ✅ `0e46b37` Azure Cognitive Services Multi-Service |
| #140 | ✅ `a2292c0` Azure Bot Service |

### Nothing uncommitted — repo is clean

## Planned Next Patterns (#141–#150)

| # | Pattern | Path |
|---|---|---|
| 141 | Azure Container Registry (Premium, geo-replication) | `devops/acr-premium/` |
| 142 | Azure Static Web Apps (Hybrid Rendering) | `web/static-web-apps-hybrid/` |
| 143 | Azure OpenAI Batch API | `ai-ml/openai-batch/` |
| 144 | Azure Event Hubs Capture to ADLS | `data/event-hubs-capture/` |
| 145 | Azure Service Bus Dead Letter Processing | `integration/service-bus-dlq/` |
| 146 | Azure Monitor Workbooks | `devops/monitor-workbooks/` |
| 147 | Azure Network Watcher | `networking/network-watcher/` |
| 148 | Azure Policy Exemptions | `governance/policy-exemptions/` |
| 149 | Azure Cost Management + Budgets | `governance/cost-management/` |
| 150 | Azure Lighthouse (CSP Delegation) | `governance/azure-lighthouse/` |

## Relevant Files / Directories

### Tracking files (updated every pattern)
- `README.md` — index table has 140 rows (last = #140 Bot Service)
- `catalog/azure-architecture-catalog.yaml` — entries through #140
- `IMPLEMENTATION_LOG.md` — footer stats outdated; append fresh entries
- `CONTINUATION_PROMPT.md` — this file

### Key Reference Files
- `_template/` — reference structure for all patterns
- `catalog/azure-architecture-catalog.yaml` — append before `# Made with Bob`

---

**To resume**: Run `git status` to confirm clean repo, then write and process #141–#150 using the same per-pattern workflow: write Terraform → validate → write Bicep → build → write README + ARCHITECTURE → update README.md + catalog → commit + push.
