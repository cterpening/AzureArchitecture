# Contributing to AzureSandbox

Thank you for contributing. This document covers everything needed to add a pattern, keep it CAF-compliant, and get it merged.

---

## Table of contents

1. [Repo structure](#repo-structure)
2. [Adding a new pattern](#adding-a-new-pattern)
3. [CAF compliance requirements](#caf-compliance-requirements)
4. [Commit conventions](#commit-conventions)
5. [Pull request checklist](#pull-request-checklist)
6. [Running the CAF scan locally](#running-the-caf-scan-locally)

---

## Repo structure

```
<category>/<pattern-slug>/
  terraform/
    main.tf                # Entry point for the native Terraform configuration
    variables.tf           # Input variables with sane defaults
    locals.tf              # Computed names, tag map
    outputs.tf             # Useful resource IDs / endpoints
    monitoring.tf          # Log Analytics + diagnostic settings (if split out)
    terraform.tfvars.example
    tests/                 # Terraform mock-plan suites
  README.md                # What the pattern does, when to use it
  ARCHITECTURE.md          # Diagram + design decisions
  assessment/
    CAF_ASSESSMENT.md      # 5-pillar CAF assessment (see template)
  bicep/                   # Optional Bicep equivalent
  examples/                # Optional tfvars examples
```

### Categories

| Category | What belongs here |
|---|---|
| `ai-ml/` | AI, ML, cognitive services, OpenAI |
| `compute/` | VMs, AKS, Container Apps, Functions, Service Fabric |
| `data/` | Analytics, streaming, Databricks, Synapse, Fabric |
| `database/` | SQL, Cosmos DB, PostgreSQL, MySQL, Redis |
| `devops/` | CI/CD, ACR, monitoring, dashboards, load testing |
| `disaster-recovery/` | Backup, site recovery, failover |
| `governance/` | Policy, management groups, Blueprints, tags |
| `hpc/` | CycleCloud, HPC Cache, batch HPC |
| `hybrid/` | Arc, AVS, Stack HCI, migration |
| `industry/` | Vertical solutions (healthcare, gaming, SAP, IoT) |
| `integration/` | APIM, Event Grid, Service Bus, Logic Apps |
| `networking/` | VNets, firewalls, DNS, load balancers, gateways |
| `reliability/` | Multi-region, zones, mission-critical patterns |
| `security/` | Key Vault, Defender, Sentinel, identity, zero-trust |
| `storage/` | Blob, Files, NetApp, Elastic SAN, lifecycle |
| `web/` | App Service, Static Web Apps, Front Door, CDN |
| `custom/` | Internal patterns not from Azure Architecture Center |

---

## Adding a new pattern

### 1. Choose a slug

Use lowercase kebab-case matching the Azure service or scenario name. Keep it short but descriptive — e.g. `aks-workload-identity`, `cosmos-db-serverless`.

### 2. Create the folder structure

```powershell
$cat  = "compute"          # category
$slug = "my-new-pattern"   # slug

New-Item -ItemType Directory "$cat/$slug/terraform", "$cat/$slug/assessment"
Copy-Item "_template/assessment/CAF_ASSESSMENT.md" "$cat/$slug/assessment/"
```

### 3. Write `terraform/main.tf`

A minimal compliant `main.tf` must contain at minimum:

```hcl
locals {
  common_tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}
```

See [CAF compliance requirements](#caf-compliance-requirements) for the full checklist.

### 4. Register in the catalog

Add an entry to [`catalog/azure-architecture-catalog.yaml`](catalog/azure-architecture-catalog.yaml):

```yaml
- id: 270
  name: "My New Pattern"
  category: compute
  slug: my-new-pattern
  origin: azure-architecture-center   # or "custom"
  source: "https://learn.microsoft.com/..."
  terraform: true
  bicep: false
  tags: [aks, identity]
```

### 5. Write the assessment

Fill in [`_template/assessment/CAF_ASSESSMENT.md`](_template/assessment/CAF_ASSESSMENT.md) for your pattern. The assessment must include:

- Overall compliance table (sandbox % / prod %)
- "What the feature flags do and why" table (if variables gate behaviour)
- Per-pillar ✅/❌ sections (Cost, Security, Reliability, Performance, Operations)
- Remediation plan table with priority / effort
- Revision history table

Scores must be grounded in the actual Terraform — not docs, diagrams, or aspirations.

---

## CAF compliance requirements

Every pattern **must pass all three checks** in `scripts/caf-scan.ps1` before merging:

### 1. All 6 mandatory CAF tags

The following keys must appear in `locals.tf`, `variables.tf`, or `main.tf`:

| Key | Example value |
|---|---|
| `Environment` | `"dev"` / `"staging"` / `"prod"` |
| `Workload` | `"my-pattern"` |
| `ManagedBy` | `"Terraform"` |
| `Owner` | `"platform-team@example.com"` |
| `CostCenter` | `"Engineering"` |
| `DataClassification` | `"Internal"` / `"Confidential"` / `"Public"` |

Use `DataClassification = "Confidential"` for any pattern that handles AI-generated content, personal data, or secrets.

### 2. Managed identity

Every pattern must have one of:
- An `identity { type = "SystemAssigned" }` block on a primary resource, **or**
- An `azurerm_user_assigned_identity` resource

Use `SystemAssigned` on the primary workload resource where the provider supports it. Add a `azurerm_user_assigned_identity` resource for patterns where the primary resource doesn't support the `identity` block (e.g. management groups, static sites).

### 3. Diagnostic settings

Every pattern must have an `azurerm_monitor_diagnostic_setting` resource pointing at an `azurerm_log_analytics_workspace`. Use `category_group = "allLogs"` rather than specific category names for portability:

```hcl
resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-${local.slug}"
  target_resource_id         = azurerm_<primary_resource>.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
```

---

## Commit conventions

```
<type>(<scope>): <short description>

<optional body>
```

| Type | When to use |
|---|---|
| `feat` | New pattern, new script, new template |
| `fix` | Bug fix in existing Terraform or script |
| `caf` | CAF compliance fix (tags, identity, diag settings, assessment) |
| `refactor` | Code restructure without behaviour change |
| `docs` | README, ARCHITECTURE.md, assessment only |
| `chore` | Catalog update, file move, BACKLOG update |

**Examples:**

```
feat(compute): add aks-workload-identity pattern (#270)

caf(networking): add managed identity + diag settings to hub-spoke-topology

docs(ai-ml): Rev B CAF assessment for azure-openai-chat-baseline (~72%)

chore: archive PHASE_5_AUDIT_TRACKER.md, move stale docs to _archive/
```

Scope is the `category/slug` path or `scripts` / `catalog` / `docs`.

---

## Pull request checklist

Before opening a PR, verify:

- [ ] `scripts/caf-scan.ps1` reports ✅ for your pattern(s)
- [ ] `terraform fmt` has been run on all modified `.tf` files
- [ ] `catalog/azure-architecture-catalog.yaml` updated with correct ID, slug, origin
- [ ] `assessment/CAF_ASSESSMENT.md` written using the template
- [ ] `README.md` describes the pattern purpose, prerequisites, and usage
- [ ] No hardcoded subscription IDs, tenant IDs, or real secrets
- [ ] New variables have `description` and a safe `default`

---

## Running the CAF scan locally

```powershell
# From repo root
./scripts/caf-scan.ps1

# Target report written to:
# scripts/caf-scan-report.md
```

Re-run the scan after any Terraform change before committing. The CI workflow also runs it on every PR.
