# Static Web Apps host in Bicep

`main.bicep` targets an existing resource group. It provisions a Static Web Apps host and optional custom-domain registration. It does not deploy site files, an API backend, or a pipeline. `parameters.example.json` uses the Free SKU with monitoring off. Set `skuTier` and `skuSize` to matching values; enable the workspace and Application Insights together via `enableApplicationInsights`.

From the starter root, run `python bicep/tests/validate.py` with standalone Bicep on PATH. This compiles offline and checks the host, conditional resources, and absence of a deployment-token output. It does not validate against a live Azure subscription.

Configure and validate DNS and publish content separately. The template does not output the deployment token. Follow [Microsoft’s deployment token guidance](https://learn.microsoft.com/en-us/azure/static-web-apps/deployment-token-management) rather than printing it in pipeline logs or exposing it in deployment outputs. Consider the old template's deployment history if it was already used.

The [CAF integration guide](CAF_INTEGRATION_GUIDE.md) describes a separate Storage/CDN/Front Door design, not the resources in `main.bicep`. See the [starter README](../README.md) for the Terraform/Bicep comparison.
