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
`ba846f7` — `chore: update CONTINUATION_PROMPT — patterns #102-#121 all complete`

### All Patterns #1–#121 — ALL COMMITTED + PUSHED

| Range | Status |
|---|---|
| #1–#79 | ✅ committed (prior sessions) |
| #80–#101 | ✅ committed (prior sessions) |
| #102 | ✅ `e349c6c` Azure Container Apps Jobs |
| #103 | ✅ `c56c715` Azure Managed Grafana |
| #104 | ✅ `92afc8e` Azure Load Testing |
| #105 | ✅ `8937b62` Azure Arc-Enabled Kubernetes |
| #106 | ✅ `e65ab3f` Azure Service Bus Premium |
| #107 | ✅ `a99c7fc` Azure OpenAI Assistants API |
| #108 | ✅ `1ad66f7` Azure Cosmos DB Synapse Link |
| #109 | ✅ `3dc1123` Azure Front Door + Private Link |
| #110 | ✅ `ce8e14f` Azure Monitor Baseline |
| #111 | ✅ `0d84524` Azure Backup + Recovery Services Vault |
| #112 | ✅ `9d35fd9` Azure Site Recovery |
| #113 | ✅ `09750a1` Azure Communication Services |
| #114 | ✅ `8d6884b` Azure Event Grid MQTT Namespace |
| #115 | ✅ `4dafa8c` Azure Arc-Enabled SQL Server |
| #116 | ✅ `1fe609a` Azure Container Apps with Dapr |
| #117 | ✅ `631e87b` Azure CDN + Blob Static Site |
| #118 | ✅ `b8e7afe` AKS Workload Identity |
| #119 | ✅ `e54713c` Azure AI Content Safety |
| #120 | ✅ `c2bc379` Azure Policy + Defender for Cloud |
| #121 | ✅ `240cb08` Azure Spring Apps Standard (v2) |

### Nothing uncommitted — repo is clean

## Planned Next Patterns (#122–#131)

| # | Pattern | Path |
|---|---|---|
| 122 | Azure Virtual Desktop (AVD) | `compute/azure-virtual-desktop/` |
| 123 | Azure NetApp Files | `storage/azure-netapp-files/` |
| 124 | Azure Databricks Unity Catalog | `data/databricks-unity-catalog/` |
| 125 | Azure AI Search (Semantic) | `ai-ml/ai-search-semantic/` |
| 126 | Azure Private DNS Zones | `networking/private-dns-zones/` |
| 127 | Azure Traffic Manager | `networking/traffic-manager/` |
| 128 | Azure Bastion (Developer SKU) | `networking/azure-bastion/` |
| 129 | Azure Monitor Alerts + Action Groups | `devops/monitor-alerts-action-groups/` |
| 130 | Azure Service Health + Alerts | `devops/service-health-alerts/` |
| 131 | Azure Managed Grafana + Prometheus | `devops/grafana-prometheus/` |

## Relevant Files / Directories

### Tracking files (updated every pattern)
- `README.md` — index table has 121 rows (last = #121 Spring Apps)
- `catalog/azure-architecture-catalog.yaml` — entries through #121 (~3150 lines)
- `IMPLEMENTATION_LOG.md` — footer stats outdated; append fresh entries
- `CONTINUATION_PROMPT.md` — this file

### Key Reference Files
- `_template/` — reference structure for all patterns
- `catalog/azure-architecture-catalog.yaml` — append before `# Made with Bob`

---

**To resume**: Run `git status` to confirm clean repo, then write and process #122–#131 using the same per-pattern workflow: write Terraform → validate → write Bicep → build → write README + ARCHITECTURE → update README.md + catalog → commit + push.
