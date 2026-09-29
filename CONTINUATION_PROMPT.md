# AzureSandbox Continuation Prompt

## Repo Charter

This is a **living repository** — a starting point for Azure IaC work, not a static snapshot.
It is intended to be used as-is for sandbox exploration, or forked as a template for real workloads.

### Three types of ongoing work

| Work type | Description |
|---|---|
| **New patterns** | Add new Architecture Center or custom patterns following the folder convention |
| **Pattern quality** | Improve existing patterns — CAF gaps, model version updates, hardening |
| **Maintenance** | Model inventory review (6-month), check for new Architecture Center articles, retire stale entries |

---

## Folder Convention (IMPORTANT)

- **`origin: azure-architecture-center`** patterns → `<category>/<slug>/`
  - Source URL must point to a specific `learn.microsoft.com/en-us/azure/architecture/` article
- **`origin: custom`** patterns (new) → `custom/<category>/<slug>/`
  - Source URL is the best available Microsoft docs link for the service/feature
  - Existing custom entries in standard category folders are grandfathered — do NOT move them
- **Assessments** → `<pattern>/assessment/CAF_ASSESSMENT.md` (and optionally `INTEGRATION_GUIDE.md`)
  - Use `_template/assessment/CAF_ASSESSMENT.md` as the starting template

---

## AI Model Maintenance

- All OpenAI model names/versions are tracked in `ai-ml/MODEL_INVENTORY.md`
- **Review every 6 months** — update model versions, check retirement notices, fix patterns
- Next review due: **2027-03-29**
- When updating a model: fix both `main.tf` AND `bicep/main.bicep`, commit with:
  `fix: update model versions in <pattern> per MODEL_INVENTORY review`

---

## Goal
Maintain and grow a high-quality Azure IaC pattern library. Primary focus areas (in order):
1. **Quality over quantity** — CAF-compliant, validated, well-documented patterns
2. **Faithful Architecture Center coverage** — patterns with `origin: azure-architecture-center` should faithfully implement the linked article
3. **Useful custom patterns** — `origin: custom` patterns should be genuinely useful starting points, not padding

## Instructions

- **Commit + push after EACH individual pattern** — never batched
- Run without user interaction
- Each pattern needs: Terraform (`fmt` + `init -backend=false` + `validate`), Bicep (`az bicep build`), `README.md`, `ARCHITECTURE.md`, catalog entry in `catalog/azure-architecture-catalog.yaml` (before `# Made with Bob`), row in root `README.md`, `IMPLEMENTATION_LOG.md` update, then individual `git commit` + `git push`
- Follow CAF: all 6 mandatory tags (`Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`), CAF naming, managed identity, diagnostic settings
- Git push exit code 1 with `detect-secrets-stream` is **normal** — push succeeded if `main -> main` appears

## Discoveries / Known Gotchas

**Provider 3.x / HCL constraints:**
- Semicolons in single-line HCL blocks are **INVALID** — e.g. `variable "x" { type = string; default = "y" }` fails. Always use multiline HCL
- `provider "azurerm" { features {} }` inline on one line is INVALID HCL — must be multiline
- `azurerm_eventhub_namespace kafka_enabled` removed — Standard always has Kafka
- `azurerm_redis_cache redis_version` valid: `"4"` or `"6"` only (not `"7"`)
- `azurerm_redis_cache enable_non_ssl_port` deprecated — remove it
- `azurerm_eventhub_namespace_schema_group schema_type` valid: `"Avro"` or `"Unknown"` only
- `azurerm_mssql_database` Hyperscale SKU: `HS_Gen5_2` (not `"Hyperscale"`)
- `azurerm_mssql_server` AAD-only auth: add `azuread_authentication_only = true`
- `azurerm_api_center` doesn't exist in 3.x — use `azurerm_resource_group_template_deployment`
- `azurerm_recovery_services_vault` features block: use empty `features {}` — neither `recovery_services_vault` nor `recovery_services_vaults` sub-blocks are valid in 3.x
- `azurerm_eventgrid_namespace` and related resources NOT in 3.x — use `azurerm_resource_group_template_deployment`
- `azurerm_spring_cloud_service` → use `features {}` empty block; no `spring_cloud` sub-block in provider features
- `azurerm_search_service` identity block does NOT support `identity_ids` in 3.x — use `type = "SystemAssigned"` only
- `azurerm_mariadb_server` is deprecated in 3.x (retires Sept 2025) — acceptable for the pattern
- `azurerm_servicebus_queue` `enable_partitioning` deprecated in 3.x — remove it
- `azurerm_image_builder_template` does NOT exist in 3.x — use `azurerm_resource_group_template_deployment`
- `azurerm_service_fabric_managed_cluster` requires: `lb_rule` block, `vm_instance_count`, `data_disk_size_gb` in node_type
- `azurerm_orbital_spacecraft` requires `title_line` argument
- `azurerm_iot_security_solution` does NOT accept `workspace_id` or `install_custom_ca_cert` in 3.x
- `azurerm_migrate_project` does NOT exist in 3.x — use ARM template
- `azurerm_arc_kubernetes_cluster` requires a non-empty `agent_public_key_certificate` — use ARM template instead
- `azurerm_lab_service_plan` `web_rdp_access`/`web_ssh_access` valid values: `"Private"` or `"Public"` only (not `"None"`); `connection_setting` block required on lab resource
- SSH key validation in VMSS is strict — use password auth (`disable_password_authentication = false`) for validation-only patterns
- `azurerm_communication_service` ACS location must be `global`; `data_location` controls residency
- `azurerm_data_protection_backup_policy_blob_storage` `retention_duration` deprecated in 3.x — remove or use as warning; rename to `operational_default_retention_duration` in 4.x
- `azurerm_policy_set_definition` requires `policy_definition_reference` blocks (NOT `policy_definitions` JSON string argument)
- `azurerm_storage_sync_cloud_endpoint` uses `file_share_name` (NOT `file_share_id`)

**Bicep constraints:**
- Inline object shorthand `{ key: 'val'; key2: 'val2' }` causes BCP236 — always multiline
- `depends_on` → `dependsOn` (capital N) inside resource body
- Subscription-scope role assignments require `targetScope = 'subscription'`
- `environment()` must be `az.environment()` inside resource bodies
- BCP037/BCP081/BCP318/BCP036/BCP334/BCP035/BCP089 warnings are non-blocking
- In Bicep `take()` function: do NOT use backslash escaping
- Bicep param declarations with inline decorators + body on same line cause BCP019 errors — always use separate lines
- `az bicep build` version warning exits code 1 but is not an error — check ARM JSON was produced
- Policy assignments/exemptions on resource group scope in Bicep require `targetScope = 'subscription'`
- Lighthouse/managed services require `targetScope = 'subscription'`
- Azure Stack HCI `subnets` array in Bicep: each subnet must be a separate multiline object, NOT inline shorthand
- In Bicep: never reference a `resourceGroups` existing resource at subscription scope inside a resource group-scoped file — remove unused `existing` resource declarations

## Accomplished

### Last commit
`72abc6c` — `feat: add pattern #230 — Azure Kubernetes Fleet Manager (compute/azure-kubernetes-fleet)`

### Repo State
- **230 catalog entries** in `catalog/azure-architecture-catalog.yaml`
- **228 pattern directories** with `main.tf` (some early patterns predate the # numbering)
- **Root `README.md`** — 232 rows (includes pre-numbered patterns)
- **Repo is clean on `origin/main`** at commit `72abc6c`

### Patterns #201–#230 completed this session (ALL COMMITTED + PUSHED)

| # | Pattern | Path | Commit |
|---|---|---|---|
| 201 | Azure Firewall Manager | `networking/azure-firewall-manager/` | `289db8c` |
| 202 | Azure DDoS IP Protection | `security/azure-ddos-ip-protection/` | `c3cb6d8` |
| 203 | Microsoft Defender for Cloud | `security/microsoft-defender-for-cloud/` | `e44de65` |
| 204 | Azure Attestation | `security/azure-attestation/` | `4ca47cb` |
| 205 | Azure SQL MI Auto-failover | `database/azure-sql-managed-instance-auto/` | `695008c` |
| 206 | Azure CosmosDB Cassandra API | `database/azure-cosmosdb-cassandra/` | `d7cd280` |
| 207 | Azure PostgreSQL Geo-Redundant | `database/azure-postgresql-geo-redundant/` | `e502bc3` |
| 208 | Azure File Sync | `storage/azure-file-sync/` | `502f2fc` |
| 209 | Azure Storage Account Secure | `storage/azure-storage-account-secure/` | `5b3eee9` |
| 210 | Azure Backup for Blobs | `storage/azure-backup-blobs/` | `546a6d5` |
| 211 | Azure Static Web Apps + API | `web/azure-static-web-apps-api/` | `695fe44` |
| 212 | Azure App Service Environment | `web/azure-app-service-environment/` | `6c72739` |
| 213 | Azure Front Door CDN | `web/azure-front-door-cdn/` | `ffa3a44` |
| 214 | Azure Logic Apps Consumption | `integration/azure-logic-apps-consumption/` | `755c327` |
| 215 | Azure Service Bus Geo-DR | `integration/azure-service-bus-geo-dr/` | `8dfd9f1` |
| 216 | Azure Notification Hubs | `integration/azure-notification-hubs/` | `d5ea68f` |
| 217 | Azure Applied AI Services | `ai-ml/azure-applied-ai-services/` | `1130b06` |
| 218 | Azure OpenAI Embeddings | `ai-ml/azure-openai-embeddings/` | `f634953` |
| 219 | Azure Machine Learning Studio | `ai-ml/azure-machine-learning-studio/` | `bb583ed` |
| 220 | Azure Monitor Logs | `devops/azure-monitor-logs/` | `092db12` |
| 221 | Azure Dashboard | `devops/azure-dashboard/` | `0d472c0` |
| 222 | Azure Load Testing | `devops/azure-load-testing-new/` | `8b6cb82` |
| 223 | Azure Policy Initiatives | `governance/azure-policy-initiatives/` | `95ef1fc` |
| 224 | Azure Tags Governance | `governance/azure-tags-governance/` | `599cc0b` |
| 225 | Azure Managed Grafana | `devops/azure-managed-grafana/` | `64993c4` |
| 226 | Azure Data Explorer | `data/azure-data-explorer/` | `d1c5df4` |
| 227 | Azure Digital Twins | `compute/azure-digital-twins/` | `ab95971` |
| 228 | Azure Spring Apps | `compute/azure-spring-apps/` | `3f31ac6` |
| 229 | Azure Container Apps Jobs | `compute/azure-container-apps-jobs/` | `5f8fbf5` |
| 230 | Azure Kubernetes Fleet Manager | `compute/azure-kubernetes-fleet/` | `72abc6c` |

### Pattern counts by category (as of #230)

| Category | Patterns |
|---|---|
| ai-ml | 24 |
| compute | 31 |
| data | 22 |
| database | 13 |
| devops | 23 |
| disaster-recovery | 2 |
| governance | 10 |
| hybrid | 7 |
| industry | 14 |
| integration | 22 |
| networking | 25 |
| security | 15 |
| storage | 5 |
| web | 16 |
| hpc | 1 |
| reliability | 1 |

## Next Patterns to Implement (#231–#260)

The following patterns are identified as high-value gaps. Start at #231.

| # | Pattern | Path | Notes |
|---|---|---|---|
| 231 | Azure Confidential Computing (SGX VMs) | `security/azure-confidential-computing/` | DCsv3 series VMs |
| 232 | Azure Red Hat OpenShift (ARO) | `compute/azure-red-hat-openshift/` | Managed OpenShift |
| 233 | Azure VMware Solution (AVS) | `hybrid/azure-vmware-solution/` | VMware on Azure |
| 234 | Azure Arc-enabled Data Services | `hybrid/arc-data-services/` | Arc SQL MI + PostgreSQL |
| 235 | Microsoft Entra External ID (B2C) | `security/entra-external-id/` | CIAM B2C tenant |
| 236 | Azure AI Foundry | `ai-ml/azure-ai-foundry/` | AI project + hub |
| 237 | Azure Container Storage | `storage/azure-container-storage/` | NVMe/SCSI for AKS |
| 238 | Azure Elastic SAN | `storage/azure-elastic-san/` | Block storage SAN |
| 239 | Azure Payment HSM | `security/azure-payment-hsm/` | Dedicated HSM |
| 240 | Azure Backup for VMs | `disaster-recovery/backup-vms/` | RSV + VM backup policy |
| 241 | Azure Site Recovery for AVS | `disaster-recovery/site-recovery-avs/` | AVS DR |
| 242 | Multi-region Active-Active | `reliability/multi-region-active-active/` | Front Door + 2× App Service |
| 243 | Availability Zones Pattern | `reliability/availability-zones/` | Zone-redundant resources |
| 244 | Azure Operator Nexus | `industry/azure-operator-nexus/` | Telco infra pattern |
| 245 | Azure CycleCloud + Slurm | `hpc/cyclecloud-slurm/` | HPC scheduler |
| 246 | Azure Well-Architected Governance | `governance/waf-governance/` | WAF assessment automation |
| 247 | Azure Sovereign Landing Zone | `governance/sovereign-landing-zone/` | Gov cloud guardrails |
| 248 | Multi-region APIM + Event Grid | `integration/apim-event-grid-fanout/` | Event-driven API fanout |
| 249 | Azure API Management Internal VNet | `networking/apim-internal-vnet/` | APIM in internal mode |
| 250 | Azure Private Endpoint Hub | `networking/private-endpoint-hub/` | Centralized PE pattern |
| 251 | Azure Monitor SIEM (Sentinel) | `security/azure-sentinel/` | Microsoft Sentinel workspace |
| 252 | Azure Defender for Containers | `security/defender-for-containers/` | Container threat detection |
| 253 | Azure Container Registry Tasks | `devops/acr-tasks/` | ACR build automation |
| 254 | Azure DevTest Labs | `devops/devtest-labs/` | Cost-controlled dev envs |
| 255 | Azure Managed Disks ZRS | `storage/managed-disks-zrs/` | Zone-redundant disks |
| 256 | Azure NetApp Files Cross-Region | `storage/netapp-cross-region/` | ANF CRR |
| 257 | Azure Database for MySQL HA | `database/mysql-flexible-ha/` | MySQL Flexible + HA |
| 258 | Azure SQL Hyperscale | `database/sql-hyperscale/` | SQL DB Hyperscale tier |
| 259 | Azure Cosmos DB for MongoDB | `database/cosmos-mongodb/` | Cosmos MongoDB API |
| 260 | Azure Synapse Link for Cosmos DB | `data/synapse-link-cosmos/` | HTAP pattern |

## Relevant Files / Directories

### Tracking files (updated every pattern)
- `README.md` — index table, currently 232 rows
- `catalog/azure-architecture-catalog.yaml` — 230 entries, ends with `# Made with Bob` sentinel
- `IMPLEMENTATION_LOG.md` — append log entries
- `CONTINUATION_PROMPT.md` — this file

### Key Reference Files
- `_template/` — reference structure for all patterns
- `catalog/azure-architecture-catalog.yaml` — append new entries before `# Made with Bob`

---

**To resume**: Run `git status` in `c:\src\AzureSandbox` to confirm clean repo at commit `72abc6c`. Then implement patterns #231–#260 (or as many as possible) using the standard per-pattern workflow:

1. Write `main.tf` → `terraform fmt` + `terraform init -backend=false` + `terraform validate`
2. Write `bicep/main.bicep` → `az bicep build` (exit 1 = version warning only, check `.json` exists)
3. Write `README.md` + `ARCHITECTURE.md`
4. Add catalog entry in `catalog/azure-architecture-catalog.yaml` before `# Made with Bob`
5. Add row to root `README.md`
6. Append to `IMPLEMENTATION_LOG.md`
7. `git add <pattern-dir>/ catalog/ README.md IMPLEMENTATION_LOG.md`
8. `git commit -m "feat: add pattern #NNN — <Name> (<path>)"`
9. `git push`
10. Repeat for next pattern
