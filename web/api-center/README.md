# Azure API Center — API Governance Catalog

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

## Summary

API governance and discovery catalog using Azure API Center to inventory all APIs across the organization, paired with Azure API Management as the runtime gateway. API Center provides a centralized, searchable registry of APIs regardless of their implementation or hosting platform.

## Source

[Azure API Center overview](https://learn.microsoft.com/en-us/azure/api-center/overview)

## Category

`web`

## Implementation Status

✅ Implemented — Terraform + Bicep

## Architecture Overview

- **Azure API Center** — centralized API catalog with metadata, versions, deployments, and environments
- **API Management** (Developer SKU) — API gateway with policy enforcement, subscriptions, and analytics
- **Log Analytics** — APIM gateway logs and metrics

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_api_management` | API gateway and developer portal |
| `azurerm_resource_group_template_deployment` | API Center ARM template |
| `azurerm_log_analytics_workspace` | APIM diagnostics |

## Prerequisites

- Azure subscription
- `Microsoft.ApiCenter` resource provider registered
- Terraform >= 1.3.0, AzureRM provider 5.16.0

The native starter deploys API Center through `azurerm_resource_group_template_deployment` and manages API Management with AzureRM 5.16.0.

## Usage

```bash
cd web/api-center/terraform
terraform init
terraform apply -var="project_name=myproj" -var="apim_publisher_email=ops@mycompany.com"
```

## API Center Features

| Feature | Description |
|---|---|
| API inventory | Register APIs from any platform (Azure, AWS, on-prem) |
| Versions | Track API versions and lifecycle |
| Deployments | Map API versions to environments |
| Metadata | Custom properties, compliance flags |
| VS Code integration | Browse catalog directly in IDE |

## Customization

- Sync APIM APIs to API Center automatically via built-in integration
- Add custom metadata schemas for compliance tracking
- Configure API Center environments (dev, staging, prod)

## Operational Considerations

- APIM Developer SKU is for non-production use only
- API Center is free for the first 5 APIs; pricing applies above that
- APIM provisioning takes 30–45 minutes

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.58 | $48.03 | $576.41 |
| Including example usage | $2.03 | $61.83 | $742.01 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- API Center: Free tier for up to 5 APIs; Premium for governance at scale
- APIM Developer: ~$0.07/hour; use BasicV2/StandardV2 for production

## Security Considerations

- Both APIM and API Center use System-assigned MSI
- APIM supports client certificate and OAuth2 authentication
- API Center supports Azure RBAC for catalog access

## Known Gaps

- APIM APIs and products not pre-configured
- API Center → APIM sync not automated in this baseline

## Next Steps

- Add APIM API definitions and products
- Enable API Center ↔ APIM synchronization
- Configure API compliance metadata schema

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py web/api-center/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/api-center/service 0.1.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/api-center/service/0.1.0/avm/res/api-center/service). The module selects the Free SKU for the original starter's entry-level API inventory and explicitly manages its default workspace.

## AVM compatibility

**Terraform.** The reviewed Terraform registry has no published workload module for Microsoft.ApiCenter/services. The API Management gateway module models a different service.
