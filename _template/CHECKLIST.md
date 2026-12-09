# Checklist: Adding a New Solution

Use this checklist each time you implement a new Azure Architecture Center pattern.
The Azure Architecture Center site changes periodically — re-read the source article
before starting, even if you have seen the pattern before.

---

## 1. Research

- [ ] Open the source article on [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/)
- [ ] Note the exact article URL (goes in README.md and catalog YAML)
- [ ] Identify all Azure services in the reference diagram
- [ ] Note any recent updates or changelog entries on the page
- [ ] Check if a related pattern already exists in this repo (avoid duplication)

---

## 2. Create the Solution Folder

```
cp -r _template <category>/<solution-slug>
```

CAF naming rules for the slug: lowercase, hyphen-separated, matches the article topic.
Example: `web/basic-web-application`, `integration/event-driven-architecture`.

---

## 3. Fill In the Docs

- [ ] **README.md** — replace every `<!-- TODO -->` placeholder:
  - Title, source URL, category, overview
  - Components table, deployed resources table
  - Configuration variables table (add architecture-specific rows)
  - Cost estimates (rough order of magnitude is fine)
  - Known gaps and next steps
- [ ] **ARCHITECTURE.md** — fill in:
  - Architecture diagram (even a simple ASCII sketch)
  - Component details for each significant service
  - Data flow narrative
  - Networking and identity sections
  - Any intentional deviations from the reference

---

## 4. Build the Terraform Implementation

- [ ] Add one `.tf` file per service or logical group (e.g. `storage.tf`, `app-service.tf`)
- [ ] Follow the naming convention: `<abbreviation>-<project>-<env>-<suffix>`
  - Reference: [CAF abbreviations](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-abbreviations)
- [ ] Use `local.common_tags` on every resource
- [ ] Use `azurerm_resource_group.main.location` and `.name` — never hardcode
- [ ] Add diagnostic settings in `terraform/monitoring.tf` for each resource that supports them
- [ ] Add an `rbac.tf` for any role assignments
- [ ] Update `terraform/variables.tf` with architecture-specific variables
- [ ] Update `terraform/outputs.tf` with architecture-specific outputs (mark sensitive values)
- [ ] Update `terraform/terraform.tfvars.example` with architecture-specific examples
- [ ] Pin the azurerm provider to the minor version you tested (e.g. `~> 3.116`)

### Validation

```powershell
terraform -chdir=terraform fmt -recursive
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
```

---

## 5. Build the Bicep Mirror

- [ ] Add resources to `bicep/main.bicep` — keep params in sync with Terraform variables
- [ ] Use `union(tags, commonTags)` — same tag strategy as Terraform
- [ ] Add diagnostic settings for each resource that supports them
- [ ] Update `bicep/parameters.example.json` with architecture-specific parameters

### Validation

```powershell
az bicep build --file bicep/main.bicep
```

---

## 6. Register in the Catalog

- [ ] Add an entry to [catalog/azure-architecture-catalog.yaml](../catalog/azure-architecture-catalog.yaml):
  - `id`: `<category>-<solution-slug>` (hyphenated, no spaces)
  - `status`: `in-progress` while building, `implemented` when done
  - `source.article_url`: the exact learn.microsoft.com URL
  - `implementation.type`: `terraform,bicep`
  - `tags`: include all Azure service names and IaC tools

- [ ] Add a row to the **Current Index** table in [README.md](../README.md)

---

## 7. CAF Assessment (Optional but Recommended)

- [ ] Run through the five pillars: Security, Reliability, Operational Excellence,
      Performance Efficiency, Cost Optimization
- [ ] Note the gaps in the README.md **Known Gaps** section
- [ ] Create a `CAF_ASSESSMENTS/<SOLUTION>_ASSESSMENT.md` if a detailed writeup is warranted
- [ ] Add the assessment to [CAF_EVALUATION_MASTER.md](../CAF_EVALUATION_MASTER.md)

---

## 8. Final Review

- [ ] All `<!-- TODO -->` placeholders removed from README.md and ARCHITECTURE.md
- [ ] Source URL is correct and resolves
- [ ] `catalog/azure-architecture-catalog.yaml` status set to `implemented`
- [ ] Root `README.md` index table updated with ✅
- [ ] No secrets, subscription IDs, or tenant IDs committed
- [ ] `terraform/terraform.tfvars` and `bicep/parameters.json` are in `.gitignore`
