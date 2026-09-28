# Azure Architecture Center IaC — Continuation Prompt

> **Purpose**: Paste this file's contents into a new chat to resume this project from the current state.
> **Keep this file updated** after each batch: bump the "Current state" section and remove completed rows from the table.

---

## Context

This is an ongoing project in `C:\src\AzureSandbox`. The repo contains **Azure Architecture Center patterns** implemented as Terraform + Bicep IaC. The goal is to continue adding more patterns from the [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/browse/). `C:\src\AgenticDevelopment` and `C:\src\AISkillsVSC` are read-only reference repos.

---

## Rules (carry forward unchanged)

- **Commit + push after EACH individual pattern** — never batched
- Run without user interaction — save questions for later
- Each pattern needs: Terraform (`fmt` + `init` + `validate`), Bicep (`az bicep build`), `README.md`, `ARCHITECTURE.md`, catalog entry in `catalog/azure-architecture-catalog.yaml`, row in root `README.md`, `IMPLEMENTATION_LOG.md` update, then individual `git commit` + `git push`
- Follow CAF: all 6 mandatory tags (`Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`), CAF naming, managed identity, diagnostic settings
- Use `_template/` folder conventions

---

## Known Gotchas (must carry forward)

- **No semicolons** as separators in Terraform HCL — always newlines
- **Bicep inline object shorthand** `{ key: 'val'; key2: 'val2' }` causes BCP236 — always expand to multiline
- `az bicep build` version warning (`v0.47.x available`) exits code 1 but is NOT an error — check ARM JSON was produced
- `azurerm_linux_web_app` — do NOT use `application_insights_key` inside `site_config`; use `app_settings` map instead
- `azurerm_mssql_managed_instance` requires `license_type`
- Policy definitions/initiatives in Bicep require `targetScope = 'subscription'` — use a module for regional resources
- `recovery_services_vaults` (plural) is the correct Terraform `features {}` block name
- AKS Fleet Manager: `kubernetes_fleet_id` (not `kubernetes_fleet_manager_id`)
- `utcNow()` in Bicep can only be used as a parameter default value
- Synapse workspace: use `SystemAssigned` identity (not `UserAssigned`)
- Git push exit code 1 with `detect-secrets-stream` output is **normal** — push succeeded if `main -> main` appears
- `az bicep build` BCP037/BCP081 linter warnings (type library behind API) are warnings only, not errors
- `azurerm_cognitive_account` with `network_acls` also requires `custom_subdomain_name`
- `azurerm_firewall` does NOT support an `identity {}` block in provider 3.x
- `azurerm_eventgrid_namespace` / `azurerm_eventgrid_namespace_topic` do NOT exist in azurerm 3.x — use `azurerm_eventgrid_topic` and `azurerm_eventgrid_domain` instead
- `azurerm_kusto_cluster` name must be alphanumeric only (no dashes) — pattern: `adx${projectName}${environment}${suffix}`
- `azurerm_dedicated_hardware_security_module` valid SKU: `payShield10K_LMK1_CPS60`
- `azurerm_vmware_private_cloud` does NOT expose `vcenter_identity_sources` as an output attribute
- Healthcare APIs BCP081 warnings are non-blocking (type library not published for newer API versions)
- ACR name minimum length is 5 — use `acr${projectName}${suffix}` prefix (not `cr`)
- `azurerm_servicebus_queue` TTL argument is `default_message_ttl` (not `default_message_timetoloive`)
- `workload_autoscaler_profile { keda_enabled = true }` requires AKS API ≥ 2023-01-02-preview (azurerm ~> 3.x supports it)
- ACR CMK encryption requires `UserAssigned` identity (not `SystemAssigned`) — identity must exist before registry creation
- `azurerm_cdn_endpoint` output attribute is `fqdn` (not `host_name`)
- Bicep `environment()` must be qualified as `az.environment()` inside resource definitions
- Bicep `staticWebsite` on Storage accounts triggers BCP037 (type library gap) — non-blocking, ARM deploys correctly

---

## Current State

- **Branch**: `main`
- **Last commit**: `8962c0d` — `feat: #71 Azure Static Web Apps with Blob + CDN`
- **Patterns implemented**: 71 (all pushed)
- **Next pattern**: **#72 — Azure AI Document Intelligence** (see Remaining Patterns table)

### Tracking files

| File | What to update |
|---|---|
| `IMPLEMENTATION_LOG.md` | Add `[x]` entry at top of To Do list; bump "Current Next Item" |
| `README.md` | Append row to the Current Index table (last row is #66) |
| `catalog/azure-architecture-catalog.yaml` | Append entry before `# Made with Bob` at end of file |

---

## Patterns Needing Updates (Priority — do these before new patterns)

| Priority | Pattern | Path | What to Fix |
|----------|---------|------|-------------|
| P1 | Azure Spring Apps Enterprise | `compute/azure-spring-apps/` | Add `## Migration Path` section in README pointing to Container Apps; add `# RETIREMENT: 2028-03-31` comment in `main.tf`; keep IaC intact but make retirement unmissable |
| P2 | MLOps v2 | `ai-ml/mlops-v2/` | Audit for azureml SDK v1 references (`azureml-sdk`, `azureml-pipeline-*`); replace with SDK v2 (`azure-ai-ml`) names; confirm `azurerm_machine_learning_*` resources match current GA |
| P3 | Azure OpenAI Chat Baseline | `ai-ml/azure-openai-chat-baseline/` | Replace `text-davinci-003`, `gpt-35-turbo-0301`, `gpt-4-0314` with current model names (`gpt-4o`, `gpt-4o-mini`, `gpt-4-turbo`); update `model_version` in Bicep/TF blocks |
| P4 | Synapse Analytics End-to-End | `data/synapse-analytics-end-to-end/` | Add `## Fabric Migration Notice` in README; add `# CONSIDER: Microsoft Fabric` comment in `main.tf`; link to official migration guide |
| P5 | AI Foundry RAG + AI Search | `ai-ml/azure-ai-foundry-rag/` | Verify `azurerm_cognitive_account` uses `ai_services` kind; confirm AI Foundry Hub API version is 2024-04-01-preview or later; update ARCHITECTURE.md for `azureml-ai-inference` SDK |

---

## Remaining Patterns

Patterns #72–#101 from the gap analysis. Ordered by Azure Architecture Center browse page grouping.

| # | Pattern | Category | Path |
|---|---------|----------|------|
| 72 | Azure AI Document Intelligence | `ai-ml` | `ai-ml/ai-document-intelligence/` |
| 73 | Azure Machine Learning Batch Inference Pipeline | `ai-ml` | `ai-ml/aml-batch-inference/` |
| 74 | LLM Fine-Tuning on Azure AI Foundry | `ai-ml` | `ai-ml/ai-foundry-llm-fine-tuning/` |
| 75 | Responsible AI Governance Dashboard | `ai-ml` | `ai-ml/responsible-ai-dashboard/` |
| 76 | Multi-Modal AI — Vision + Language (GPT-4o Vision) | `ai-ml` | `ai-ml/multimodal-vision-language/` |
| 77 | Azure Container Instances — Simple Container Workloads | `compute` | `compute/container-instances/` |
| 78 | Azure Functions Premium — Event-Driven Serverless | `compute` | `compute/functions-premium-event-driven/` |
| 79 | Azure Service Fabric Stateful Microservices | `compute` | `compute/service-fabric-stateful/` |
| 80 | Azure Batch HPC Rendering Farm | `compute` | `compute/azure-batch-rendering/` |
| 81 | Microsoft Purview Data Governance | `data` | `data/purview-data-governance/` |
| 82 | Event Hubs Kafka Endpoint — Kafka-Compatible Streaming | `data` | `data/event-hubs-kafka/` |
| 83 | Azure Stream Analytics + Power BI Real-Time Dashboard | `data` | `data/stream-analytics-powerbi/` |
| 84 | Virtual WAN Hub-and-Spoke at Scale | `networking` | `networking/virtual-wan-hub-spoke/` |
| 85 | ExpressRoute + VPN Failover Hybrid Connectivity | `networking` | `networking/expressroute-vpn-failover/` |
| 86 | Azure DDoS Protection Standard | `networking` | `networking/ddos-protection/` |
| 87 | Azure Key Vault + Managed HSM | `security` | `security/key-vault-managed-hsm/` |
| 88 | Microsoft Entra External ID (B2C) | `security` | `security/entra-external-id-b2c/` |
| 89 | Privileged Identity Management + Conditional Access | `security` | `security/pim-conditional-access/` |
| 90 | Azure API Center — API Governance Catalog | `web` | `web/api-center/` |
| 91 | Azure SignalR Service — Real-Time Web | `web` | `web/signalr-realtime/` |
| 92 | Web Application Firewall Standalone (App Gateway WAF v2) | `web` | `web/app-gateway-waf-v2/` |
| 93 | Azure SQL Hyperscale | `database` | `database/sql-hyperscale/` |
| 94 | Azure Database for MySQL Flexible Server | `database` | `database/mysql-flexible-server/` |
| 95 | Azure Managed Redis | `database` | `database/managed-redis/` |
| 96 | Azure Data Share — Cross-Tenant Data Sharing | `integration` | `integration/data-share/` |
| 97 | Event Hubs Schema Registry | `integration` | `integration/event-hubs-schema-registry/` |
| 98 | Retail Personalization Engine | `industry` | `industry/retail-personalization/` |
| 99 | Finance — Payment Processing and Fraud Detection | `industry` | `industry/finance-payment-fraud/` |
| 100 | Manufacturing — Connected Factory / Industry 4.0 | `industry` | `industry/connected-factory-iiot/` |
| 101 | Azure CycleCloud HPC on Azure | `hpc` | `hpc/cyclecloud-hpc/` |

> **Note on #101**: introduces new top-level category `hpc/` — add a new category block to `catalog/azure-architecture-catalog.yaml` and root `README.md` alongside the pattern entry.

---

## Completed Patterns (reference)

| # | Pattern | Category | Path | Commit |
|---|---------|----------|------|--------|
| 1–46 | (see git log) | various | various | various |
| 47 | Azure Mission-Critical Baseline | reliability | `reliability/mission-critical-baseline/` | — |
| 48 | Azure Front Door + WAF Global Ingress | networking | `networking/front-door-waf/` | — |
| 49 | Azure Data Factory ETL Pipeline | data | `data/data-factory-etl/` | — |
| 50 | Azure Databricks Delta Lake | data | `data/databricks-delta-lake/` | — |
| 51 | Azure Cache for Redis | data | `data/azure-cache-redis/` | — |
| 52 | Azure Logic Apps Enterprise Integration | integration | `integration/logic-apps-enterprise/` | — |
| 53 | Azure SQL Database Elastic Pools | database | `database/sql-elastic-pools/` | — |
| 54 | Microservices with Dapr on AKS | compute | `compute/aks-dapr-microservices/` | — |
| 55 | Azure OpenAI with APIM Token Throttling | ai-ml | `ai-ml/openai-apim-gateway/` | — |
| 56 | Azure Cosmos DB for PostgreSQL (Citus) | database | `database/cosmos-db-postgresql/` | — |
| 57 | Azure Event Grid Event-Driven Architecture | integration | `integration/event-grid-driven/` | — |
| 58 | Azure VMware Solution (AVS) | hybrid | `hybrid/azure-vmware-solution/` | — |
| 59 | Azure Stack HCI | hybrid | `hybrid/azure-stack-hci/` | — |
| 60 | Azure Data Explorer (Kusto) Analytics | data | `data/azure-data-explorer/` | — |
| 61 | Azure AI Search Semantic + Vector RAG | ai-ml | `ai-ml/ai-search-vector-rag/` | — |
| 62 | Azure Landing Zone (Enterprise Scale) | governance | `governance/enterprise-scale-landing-zone/` | `4e4e56c` |
| 63 | SWIFT Connectivity on Azure | industry | `industry/swift-on-azure/` | `0b3db73` |
| 64 | Azure Healthcare APIs (FHIR) | industry | `industry/healthcare-apis-fhir/` | `f119a9c` |
| 65 | Azure Kubernetes Service with KEDA | compute | `compute/aks-keda-autoscaling/` | `29dd78f` |
| 66 | Azure Container Registry with Geo-Replication | devops | `devops/container-registry-geo-replication/` | `6c31e71` |
| 67 | Azure App Configuration with Feature Flags | devops | `devops/app-configuration-feature-flags/` | `fe810a3` |
| 68 | Azure NAT Gateway Secure Egress | networking | `networking/nat-gateway-secure-egress/` | `dda6f8e` |
| 69 | Azure Database for PostgreSQL Flexible Server | database | `database/postgresql-flexible-server/` | `ee8133e` |
| 70 | Azure Notification Hubs Mobile Push | integration | `integration/notification-hubs-mobile-push/` | `b3bfec2` |
| 71 | Azure Static Web Apps with Blob + CDN | web | `web/static-web-apps-cdn/` | `8962c0d` |

---

## How to Continue

1. Open a new chat with Bob in `C:\src\AzureSandbox`
2. Paste the contents of this file as your first message
3. Add new pattern rows to the **Remaining Patterns** table above
4. Say **"continue"** — Bob will start at the first remaining pattern and work through the list
5. After each pattern is committed and pushed, Bob will continue automatically

> **Update this file** at the end of each session: move completed rows to the Completed table, bump "Last commit" and "Next pattern", and add any new gotchas discovered.
