# Static website host with Azure Static Web Apps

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

Terraform: `enable_monitoring = false` disables both telemetry resources. With monitoring on, `enable_application_insights = false` keeps just the workspace. Creating these resources alone does not wire up request telemetry or alerts. If updating an existing Terraform deployment, inspect the plan first: the workspace address moves to `azurerm_log_analytics_workspace.main[0]`; intentionally disabling monitoring can plan destruction of existing telemetry resources.

Protect Terraform state as a secret. Do not print the deployment token in logs. Use [Microsoft's token management guidance](https://learn.microsoft.com/en-us/azure/static-web-apps/deployment-token-management) for a content deployment. If the old Bicep template was deployed, its token might already be in the deployment history; removing the output does not revoke it. Review that exposure and rotate the token through the normal workflow if warranted.

## Verify offline

From this directory:

```sh
terraform init -backend=false
terraform validate
terraform test
python bicep/tests/validate.py
```

Terraform tests require Terraform 1.7+ for mock providers and use plans only. The Bicep test requires a standalone Bicep CLI (or pass `--bicep <path>`). These checks verify the host shape, monitoring options and Bicep output contract. They do not deploy to Azure or verify DNS, content deployment, API routing, billing, or service availability in a given cloud.

See [architecture notes](ARCHITECTURE.md), the [Terraform settings example](terraform.tfvars.example), and the [Bicep entry point](bicep/README.md).
