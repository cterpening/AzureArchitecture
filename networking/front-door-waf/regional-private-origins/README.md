# Secure global ingress with two private regional origins

This companion deploys a Front Door Premium endpoint with a prevention-mode WAF and two independent regional App Service plans and web apps. The Azure Architecture Center design illustrates the pattern with regional static websites. Here each origin runs a small Node.js service that returns its role and region, so failover is observable without deploying a separate application package. [Network secure ingress pattern](https://learn.microsoft.com/en-us/azure/architecture/pattern-implementations/network-secure-ingress)

The uncached route covers `/*`, redirects HTTP clients to HTTPS and connects to each origin over HTTPS with hostname verification. App Service public network access is disabled from creation. Each origin requests a separate Front Door-managed Private Link connection to its corresponding site. The WAF uses Microsoft Default Rule Set 2.1 and blocks the benign acceptance path `/waf-check`. Access, health probe and WAF logs go to Log Analytics.

Front Door sends `HEAD /health` every 30 seconds. An origin qualifies with three successful responses in the latest four probes. The primary has priority 1 and the secondary has priority 2. If every origin is unhealthy, Azure can distribute traffic across the whole group. The acceptance test exercises one healthy origin at all times. [Front Door probe behavior](https://learn.microsoft.com/en-us/azure/frontdoor/health-probes)

## Deploy

Choose a globally unique suffix of 3–15 lowercase letters or digits. The default regions are East US 2 and West US 2. For other regions, check both Front Door Private Link support and App Service P1v3 capacity. Use a separate state or resource group for this companion. Front Door Premium, two App Service plans and log ingestion incur charges. [Private Link region availability](https://learn.microsoft.com/en-us/azure/frontdoor/private-link#region-availability)

From this directory, choose one deployment entry point. Terraform creates its resource group. The Bicep command uses an existing resource group in `RG`.

```bash
export ARM_SUBSCRIPTION_ID="$(az account show --query id -o tsv)"
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="name_suffix=$SUFFIX" -out=ingress.tfplan
terraform -chdir=terraform apply ingress.tfplan
```

```bash
az deployment group create -g "$RG" -n regional-ingress --template-file bicep/main.bicep --parameters nameSuffix="$SUFFIX"
```

Both deployments expose the Front Door endpoint hostname and the two web app names. For each web app, an owner with private-endpoint approval permissions must review the pending connection from the expected Front Door profile. Match the target resource and request message to that origin before approving the specific connection ID.

```bash
az network private-endpoint-connection list --name "$APP" -g "$RG" --type Microsoft.Web/sites
az network private-endpoint-connection approve --id "$REVIEWED_CONNECTION_ID"
```

Allow time for both approvals and global edge configuration propagation. Verify both requests show `Approved` before testing traffic. [Connect Front Door privately to App Service](https://learn.microsoft.com/en-us/azure/frontdoor/standard-premium/how-to-enable-private-link-web-app)

## Test a deployed endpoint

1. From a public client, fetch the Front Door endpoint and confirm the JSON identifies the primary region. The WAF check should return 403. Obtain each web app's actual default hostname with `az webapp show -g "$RG" -n "$APP" --query defaultHostName -o tsv`. Attempt direct public access to both hostnames and verify access is denied and the workload marker is never returned.

   ```bash
   curl -fsS "https://$EDGE/"
   curl -sS -o /dev/null -w '%{http_code}\n' "https://$EDGE/waf-check"
   curl -sS -o /dev/null -w '%{http_code}\n' "https://$APP_HOST/"
   ```

2. In an isolated deployment, temporarily mark the secondary unhealthy with `az webapp config appsettings set -g "$RG" -n "$SECONDARY_APP" --settings ORIGIN_READY=false`. The app restarts and its probe returns 503. Observe failed probes in the health logs while the edge still serves the primary. Restore `ORIGIN_READY=true` and wait for the secondary to become healthy.

3. Repeat for the primary. Record the client location and timestamps while polling the same uncached URL. Expect the role to transition to `secondary`. Restore the primary setting to `true` and confirm traffic returns to `primary`. Real edge locations probe independently, and application restarts add latency. Confirm both origin settings and public access restrictions after the test.

4. Correlate the test interval in the workspace. Failed origin probes, access responses and the block decision verify different parts of the traffic path.

   ```kusto
   AzureDiagnostics
   | where TimeGenerated > ago(1h)
   | where Category in ("FrontDoorHealthProbeLog", "FrontDoorAccessLog", "FrontDoorWebApplicationFirewallLog")
   | order by TimeGenerated desc
   ```

## Verify locally

From the repository root, run both suites with Terraform, Bicep, Node.js and Python on the path. The Terraform suite uses the real AzureRM schema with mocked plans. The Bicep check evaluates the actual origins, private links, WAF binding, HTTPS route, startup payload and probe settings. It runs both deployed handlers on loopback and uses their real HTTP responses in a local model of the configured four-probe window. Both loss and restoration of a regional origin are exercised. Private Link approval, cloud TLS, edge WAF responses and actual edge convergence require Azure.

```bash
python scripts/audit-terraform.py --root networking/front-door-waf/regional-private-origins/terraform --output ingress-audit.json
python networking/front-door-waf/regional-private-origins/tests/check_ingress.py
```

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $18.29 | $556.30 | $6,675.60 |
| Including example usage | $18.78 | $571.10 | $6,853.14 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
