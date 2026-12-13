# Static website host with Azure Static Web Apps

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

This starter provisions the Azure Static Web Apps **host**, not a deployed website or an integrated API. Both Terraform and Bicep can create the host with Free or Standard SKU and optionally register a custom domain. Site files, an API backend, authentication rules, DNS records, and a deployment workflow are separate work.

## Architecture Center scope

- Legacy catalog reference: [Static web app with API](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/static-web-app-with-api). That URL returned HTTP 404 during this refresh.
- Current product reference: [Azure Static Web Apps overview](https://learn.microsoft.com/en-us/azure/static-web-apps/overview).
- Implementation coverage: **partial, host only**. Static Web Apps can serve globally distributed assets and route requests to a managed or linked API. Neither code path supplies those assets, provisions or links an API, or configures a build. No separate Storage, CDN, Front Door, WAF, or private networking resources are included.

## Choose an entry point

| Capability | Terraform | Bicep |
|---|---|---|
| Resource group | Creates one | Takes an existing group |
| Host | Free by default; set `sku_tier` and `sku_size` consistently | Free by default; set `skuTier` and `skuSize` consistently |
| Custom domain | Optional CNAME validation; DNS is separate | Optional registration; DNS is separate |
| Monitoring | Workspace and Application Insights on by default; switches below | Both off by default; `enableApplicationInsights` enables both |
| Identity | Existing standalone user-assigned identity definition, not attached to the host | None |
| Deployment token | Sensitive output, still stored in Terraform state | Not returned from template deployment |

Terraform sends Static Web Apps diagnostic and HTTP logs to the workspace while `enable_monitoring` is enabled. With `enable_application_insights = false`, the workspace and these host logs remain available. Disabling monitoring removes the diagnostic setting and both telemetry resources. Check the upgrade plan for the workspace move to `azurerm_log_analytics_workspace.main[0]` and for any intentional removals. Bicep provisions its documented optional telemetry resources. [Static Web Apps log categories](https://learn.microsoft.com/azure/azure-monitor/reference/supported-logs/microsoft-web-staticsites-logs)

Protect Terraform state as a secret. Do not print the deployment token in logs. Use [Microsoft's token management guidance](https://learn.microsoft.com/en-us/azure/static-web-apps/deployment-token-management) for a content deployment. If the old Bicep template was deployed, its token might already be in the deployment history; removing the output does not revoke it. Review that exposure and rotate the token through the normal workflow if warranted.

## Verify offline

From this directory:

```sh
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py
```

Terraform tests require Terraform 1.7+ for mock providers and use plans only. The Bicep test requires a standalone Bicep CLI (or pass `--bicep <path>`). These checks verify the host shape, monitoring options and Bicep output contract. They do not deploy to Azure or verify DNS, content deployment, API routing, billing, or service availability in a given cloud.

See [architecture notes](ARCHITECTURE.md), the [Terraform settings example](terraform/terraform.tfvars.example), and the [Bicep entry point](bicep/README.md).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 3 mock plans run locally. The workload uses [avm-res-web-staticsite 0.7.0](https://registry.terraform.io/modules/Azure/avm-res-web-staticsite/azurerm/0.7.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py web/static-website/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/web/static-site 0.9.6](https://github.com/Azure/bicep-registry-modules/tree/avm/res/web/static-site/0.9.6/avm/res/web/static-site).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.38 | $11.50 | $138.00 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
