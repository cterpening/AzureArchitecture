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

**Bicep constraints:**
- Inline object shorthand `{ key: 'val'; key2: 'val2' }` causes BCP236 — always multiline
- `depends_on` → `dependsOn` (capital N) inside resource body
- Subscription-scope role assignments require `targetScope = 'subscription'` with module for RG resources
- `environment()` must be `az.environment()` inside resource bodies
- BCP037/BCP081/BCP318/BCP036/BCP334 warnings are non-blocking
- In Bicep `take()` function string literals: do NOT use backslash escaping; use `'-'` and `''` directly
- In Bicep strings, `${}` IS parsed as interpolation even in single-quoted strings — use `'+'` to concatenate MQTT-style topic strings instead of literal `${...}`

**Other:**
- `az bicep build` version warning exits code 1 but is not an error — check ARM JSON was produced

## Accomplished

### Last commit
`7156aaf` — `feat: add pattern #130 — Azure Managed Grafana + Prometheus (devops/grafana-prometheus)`

### All Patterns #1–#130 — ALL COMMITTED + PUSHED

| Range | Status |
|---|---|
| #1–#79 | ✅ committed (prior sessions) |
| #80–#101 | ✅ committed (prior sessions) |
| #102–#121 | ✅ committed (prior session, last = `ba846f7`) |
| #122 | ✅ `94af908` Azure NetApp Files |
| #123 | ✅ `c377ec7` Azure Databricks Unity Catalog |
| #124 | ✅ `23ce547` Azure AI Search Semantic |
| #125 | ✅ `35610fd` Azure Private DNS Zones |
| #126 | ✅ `f5d94fc` Azure Traffic Manager |
| #127 | ✅ `a972469` Azure Bastion |
| #128 | ✅ `3d6a285` Azure Monitor Alerts + Action Groups |
| #129 | ✅ `886da2c` Azure Service Health + Alerts |
| #130 | ✅ `7156aaf` Azure Managed Grafana + Prometheus |

### Nothing uncommitted — repo is clean

## Planned Next Patterns (#131–#140)

| # | Pattern | Path |
|---|---|---|
| 131 | Azure Web PubSub | `web/azure-web-pubsub/` |
| 132 | Azure API Management (Consumption SKU) | `integration/apim-consumption/` |
| 133 | Azure Functions Durable (Fan-out/Fan-in) | `compute/functions-durable/` |
| 134 | Azure Logic Apps Standard (VNet integrated) | `integration/logic-apps-standard/` |
| 135 | Azure Cosmos DB for NoSQL (Serverless) | `data/cosmos-db-serverless/` |
| 136 | Azure Database for MariaDB | `database/mariadb/` |
| 137 | Azure IoT Central Application | `industry/iot-central/` |
| 138 | Azure Maps | `industry/azure-maps/` |
| 139 | Azure Cognitive Services Multi-Service | `ai-ml/cognitive-services/` |
| 140 | Azure Bot Service | `ai-ml/azure-bot-service/` |

## Relevant Files / Directories

### Tracking files (updated every pattern)
- `README.md` — index table has 130 rows (last = #130 Grafana + Prometheus)
- `catalog/azure-architecture-catalog.yaml` — entries through #130
- `IMPLEMENTATION_LOG.md` — footer stats outdated; append fresh entries
- `CONTINUATION_PROMPT.md` — this file

### Key Reference Files
- `_template/` — reference structure for all patterns
- `catalog/azure-architecture-catalog.yaml` — append before `# Made with Bob`

---

**To resume**: Run `git status` to confirm clean repo, then write and process #131–#140 using the same per-pattern workflow: write Terraform → validate → write Bicep → build → write README + ARCHITECTURE → update README.md + catalog → commit + push.
