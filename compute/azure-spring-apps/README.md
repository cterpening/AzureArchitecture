# Azure Spring Apps

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Azure Spring Apps is in retirement. Basic and Standard closed to new customers on March 17, 2025. Existing estates should plan migration before March 31, 2028. For a new application, evaluate Azure Container Apps or AKS and review Spring-specific dependencies. [Microsoft retirement and migration guidance](https://learn.microsoft.com/en-us/azure/spring-apps/basic-standard/retirement-announcement)

Pattern #228 — Azure Spring Apps (Basic B0) for Java microservices hosting.

> ⚠️ Azure Spring Apps retires March 31, 2028. New workloads should use Azure Container Apps.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_spring_cloud_service` | Spring Apps service (Basic B0) |
| `azurerm_spring_cloud_app` | Spring application with system identity |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.AppPlatform/Spring.

**Terraform.** The original deploys Microsoft.AppPlatform/Spring. The pinned Terraform resource and pattern indexes have no published module confirmed for this workload.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.62 | $170.82 | $2,049.84 |
| Including example usage | $6.07 | $184.62 | $2,215.44 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
