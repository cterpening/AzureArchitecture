# Azure API Management (Consumption SKU)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Azure API Management (Consumption SKU) providing serverless API gateway with per-execution billing, system-assigned managed identity, and an Echo API with rate limiting policy. The Consumption tier is ideal for dev/test and low-volume APIs — no infrastructure to manage, scales to zero when idle.

## Source

[Azure API Management Consumption tier](https://learn.microsoft.com/en-us/azure/api-management/api-management-features)

## Category

`integration`

## Status

`implemented`

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-apim-dev                                         │
│                                                                      │
│  API Management: apim-apim-dev (Consumption SKU)                    │
│   ├─ Identity: SystemAssigned                                        │
│   ├─ Gateway URL: https://apim-apim-dev.azure-api.net               │
│   └─ API: Echo API (path: /echo)                                     │
│       ├─ Backend: https://httpbin.org                                │
│       └─ Policy: rate-limit-by-key (100 calls/60s per sub/IP)       │
└─────────────────────────────────────────────────────────────────────┘
```

## Deployed Resources

| Resource | Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-{workload}-{env}` | All resources container |
| API Management | `apim-{workload}-{env}` | Consumption SKU |
| Echo API | `echo-api` | Demo API at `/echo` |
| API Policy | rate-limit-by-key | 100 calls/60s per subscription/IP |

## SKU Comparison

| Feature | Consumption | Developer | Standard | Premium |
|---|---|---|---|---|
| Pricing | Per call | Fixed/hr | Fixed/hr | Fixed/hr |
| SLA | 99.95% | None | 99.9% | 99.95% |
| VNet injection | ❌ | ❌ | ❌ | ✅ |
| Custom domains | ✅ | ✅ | ✅ | ✅ |
| Multi-region | ❌ | ❌ | ❌ | ✅ |
| Scale to zero | ✅ | ❌ | ❌ | ❌ |

## Prerequisites

- Terraform >= 1.3.0 / Azure CLI with Bicep
- APIM name must be globally unique
- Note: Consumption SKU provisions in ~1 minute; higher SKUs take 30–45 minutes

## Usage

### Terraform

```bash
cd integration/apim-consumption/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

Run this example from the starter folder containing this README.

```bash
az deployment group create \
  --resource-group rg-apim-dev \
  --template-file bicep/main.bicep \
  --parameters environment=dev workload=apim publisherEmail=myemail@example.com
```

## Test the Echo API

```bash
# Get the subscription key from APIM portal, then:
curl -H "Ocp-Apim-Subscription-Key: <key>" \
  "https://apim-apim-dev.azure-api.net/echo/get"
```

## Customization

- Add more APIs via `azurerm_api_management_api` resource
- Add `azurerm_api_management_product` for subscription-based API grouping
- Add `azurerm_api_management_logger` + App Insights for request tracing
- Switch to `Developer` or `Standard` SKU for VNet integration and SLA

## Operational Considerations

- Consumption SKU has no built-in cache — use `cache-lookup` policy with external Redis
- Developer portal is available at `https://{name}.developer.azure-api.net`
- Gateway logs include request/response details when GatewayLogs diagnostic is enabled
- Subscription keys are auto-generated; distribute via developer portal

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.57 | $17.30 | $207.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Consumption: first 1 million calls/month free; ~\$3.50/million calls beyond
- No base fee — scale to zero when idle
- Standard: ~\$700/month (fixed, regardless of call volume)

## Security Considerations

- All APIs require subscription key by default (`subscriptionRequired = true`)
- System-assigned identity enables Key Vault and backend service access without credentials
- Use OAuth 2.0 / JWT validation policies for consumer authentication
- Rate limiting policy prevents API abuse

## Known Gaps / Post-Deploy Steps

- App Insights integration not included — add `azurerm_api_management_logger` for tracing
- OAuth2/JWT validation policy not included — add for production auth
- Custom domain not configured — add `azurerm_api_management_custom_domain`

## Next Steps

- Add App Insights logger for end-to-end request tracing
- Add OAuth2 validation policy for API consumer authentication
- Import real OpenAPI specifications for production APIs

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-apimanagement-service 0.10.0](https://registry.terraform.io/modules/Azure/avm-res-apimanagement-service/azurerm/0.10.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py integration/apim-consumption/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/api-management/service 0.16.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/api-management/service/0.16.0/avm/res/api-management/service). The module sets the minimum management API version to 2021-08-01 unless configured otherwise. It retains the developer portal on supported SKUs, the original gateway networking, and Azure's service-managed TLS cipher configuration.
