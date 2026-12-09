# <!-- TODO: Architecture Title -->

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

## Overview

<!-- TODO: 2-3 sentence description of what this pattern solves and when to use it. -->

**Source**: <!-- TODO: add a Markdown link to the original Microsoft architecture article. -->

**Category**: <!-- TODO: integration | data | ai-ml | networking | security | web | compute | devops | hybrid | industry -->

**Status**: In Progress 🔄

---

## Architecture

<!-- TODO: Describe the high-level flow and how components interact. -->

### Core Components

- **<!-- Service -->**: <!-- Role in the architecture -->
- **<!-- Service -->**: <!-- Role in the architecture -->

### Key Design Decisions

- <!-- Decision and rationale -->
- <!-- Decision and rationale -->

---

## Deployed Resources

| Resource | Type | Purpose |
|----------|------|---------|
| <!-- name --> | `<!-- Microsoft.X/y -->` | <!-- purpose --> |
| Log Analytics Workspace | `Microsoft.OperationalInsights/workspaces` | Centralized logging |
| Application Insights | `Microsoft.Insights/components` | Application monitoring |

---

## Prerequisites

- Azure subscription with Contributor or equivalent role
- [Azure CLI](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli) >= 2.50
- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.0 (for Terraform deployment)
- [Bicep CLI](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/install) (for Bicep deployment)
- <!-- TODO: Any additional prerequisites (SDKs, tools, permissions) -->

---

## Deployment

### Using Terraform

```bash
# 1. Navigate to the solution folder
cd <category>/<solution-slug>/terraform

# 2. Copy and edit the variables file
cp terraform.tfvars.example terraform.tfvars

# 3. Initialize and validate
terraform init
terraform validate

# 4. Review the plan
terraform plan

# 5. Deploy
terraform apply
```

### Using Bicep

```bash
# 1. Create a resource group (or use an existing one)
az group create --name rg-<project>-dev --location eastus

# 2. Copy and edit the parameters file
cp bicep/parameters.example.json bicep/parameters.json

# 3. Preview the deployment
az deployment group what-if \
  --resource-group rg-<project>-dev \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters.json

# 4. Deploy
az deployment group create \
  --resource-group rg-<project>-dev \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters.json
```

---

## Configuration

### Key Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `project_name` | Resource naming prefix (max 12 chars) | *(required)* |
| `environment` | `dev`, `staging`, or `prod` | `dev` |
| `location` | Azure region | `eastus` |
| `log_retention_days` | Log Analytics retention (days) | `30` |
| <!-- variable --> | <!-- description --> | <!-- default --> |

<!-- TODO: Add architecture-specific configuration details, e.g. SKU choices,
feature flags, scaling options. -->

---

## Customization

<!-- TODO: Describe the most common customization scenarios, e.g.:
- Switching from Consumption to Premium plan
- Enabling private endpoints
- Adding additional regions
-->

---

## Operational Considerations

- **Scaling**: <!-- How does this architecture scale? -->
- **High Availability**: <!-- HA topology (zones, regions) -->
- **Disaster Recovery**: <!-- RTO/RPO posture, backup/restore -->
- **Key Metrics**: <!-- What to monitor in Application Insights / Log Analytics -->

---

## Cost Considerations

- **Estimated Cost (Dev)**: <!-- ~$X/month -->
- **Estimated Cost (Prod)**: <!-- ~$X/month -->
- **Cost Drivers**: <!-- What resources drive most of the cost? -->
- **Optimization Tips**: <!-- Reserved instances, scaling policies, tier choices -->

---

## Security Considerations

- **Identity**: <!-- Managed identity usage, RBAC assignments -->
- **Network**: <!-- VNet integration, private endpoints, NSG rules -->
- **Secrets**: <!-- Key Vault integration, no connection strings in config -->
- **Encryption**: <!-- At-rest and in-transit encryption posture -->

### CAF Compliance

| Pillar | Score | Notes |
|--------|-------|-------|
| Security | <!-- % --> | <!-- gaps --> |
| Reliability | <!-- % --> | <!-- gaps --> |
| Operational Excellence | <!-- % --> | <!-- gaps --> |
| Performance Efficiency | <!-- % --> | <!-- gaps --> |
| Cost Optimization | <!-- % --> | <!-- gaps --> |

---

## Known Gaps

<!-- List any known deviations from the reference architecture or CAF best practices. -->

- [ ] <!-- Gap description and remediation plan -->

---

## Next Steps

- [ ] <!-- Deploy to staging and validate -->
- [ ] <!-- Integrate with existing hub-spoke network -->
- [ ] <!-- Enable private endpoints -->
- [ ] <!-- Review and apply CAF assessment recommendations -->

---

## References

- <!-- TODO: add a Markdown link to the original Microsoft architecture article. -->
- [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/)
- [CAF Naming Conventions](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-naming)
- [CAF Resource Abbreviations](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-abbreviations)
