# Pattern #109 — Azure Front Door + Private Link Origins

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

For Front Door Premium, a private AKS load balancer and validated HTTPS to the workload, see [Front Door with a private AKS origin](aks-gateway/README.md).

For two independently deployable regional origins, Front Door and regional WAF gateways with DNS cutover, see [Mission-critical global HTTP ingress](mission-critical-http/README.md).

## Summary

Azure Front Door Premium with HTTPS-only routing, health probes, and foundation for
Private Link origin connectivity. Deploys a Premium-tier Front Door profile, a globally
distributed endpoint, an origin group with health probes and load balancing, a single
HTTPS origin, an HTTPS-redirect route, and diagnostic settings forwarding access and
health-probe logs to a Log Analytics workspace.

## Source

<https://learn.microsoft.com/en-us/azure/frontdoor/private-link>

## Category

Networking

## Implementation Status

| Layer        | Terraform (`terraform/main.tf`) | Bicep (`bicep/main.bicep`) |
|--------------|:---------------------:|:--------------------------:|
| IaC          | ✅                    | ✅                         |
| README       | ✅                    | ✅                         |
| ARCHITECTURE | ✅                    | ✅                         |

## Architecture Overview

Front Door Premium acts as the global anycast entry point. Incoming HTTP requests are
redirected to HTTPS; all traffic flows over Microsoft's backbone network to the origin
over HTTPS only. The origin group provides health probing (HEAD /health every 100 s) and
weighted load balancing. The Premium SKU is required for Private Link origin connectivity —
enabling private endpoint approval on the origin side extends this baseline to fully
private backend access without public exposure.

## Deployed Resources

| Resource Type | Name Pattern | Purpose |
|---|---|---|
| Log Analytics Workspace | `log-<base>` | Access and health-probe log retention |
| Front Door Profile (Premium) | `afd-<base>` | Global anycast entry point |
| AFD Endpoint | `endpoint-<base>` | Public hostname for client traffic |
| Origin Group | `og-<base>` | Health probe + load balancing config |
| Origin | `origin-<base>` | Backend hostname target |
| Route | `route-<base>` | HTTPS-only routing with HTTP redirect |
| Diagnostic Setting | `diag-<base>` | Access / health-probe / WAF logs to Log Analytics |

## Prerequisites

- Azure subscription with `Microsoft.Cdn` provider registered
- Azure CLI ≥ 2.53 or Bicep CLI ≥ 0.22
- Resource group created before deployment
- A reachable backend hostname (override `originHostName`)
- Premium SKU required for Private Link; Standard_AzureFrontDoor does not support it

## Usage

```bash
az deployment group create \
  --resource-group rg-<project>-<env> \
  --template-file bicep/main.bicep \
  --parameters projectName=myapp environment=prod resourceSuffix=001 \
               originHostName=app.internal.example.com \
               owner=team@example.com costCenter=CC-123
```

## Customization

| Parameter | Default | Notes |
|---|---|---|
| `originHostName` | `app.example.com` | Replace with your backend FQDN |
| `logRetentionDays` | `30` | Extend for compliance requirements |

## Operational Considerations

- Health probe interval is 100 s; tune `probeIntervalInSeconds` for latency-sensitive origins.
- `successfulSamplesRequired: 3` out of 4 samples before origin is considered healthy.
- Front Door endpoint hostnames are immutable after creation; plan naming carefully.
- WAF policy attachment requires a separate `Microsoft.Network/frontDoorWebApplicationFirewallPolicies` resource.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $10.85 | $330.00 | $3,960.00 |
| Including example usage | $11.34 | $344.80 | $4,137.54 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Premium SKU base fee applies regardless of traffic volume.
- Charges include: outbound data transfer, routing rules, health probe requests, and WAF (if enabled).
- Private Link incurs additional hourly charges per Private Endpoint connection.

## Security Considerations

- HTTPS redirect is enabled; HTTP traffic is never forwarded to the origin.
- `enforceCertificateNameCheck: true` prevents host-header injection on the origin.
- WAF log category is enabled in diagnostics; attach a WAF policy for active protection.
- Private Link (Premium SKU) eliminates public origin exposure once configured.

## Known Gaps

- No WAF policy attached; the Bicep creates the logging category but WAF is in detection mode only.
- Private Link private endpoint approval flow requires manual origin-side configuration.
- No custom domain or managed certificate — endpoint uses the default `*.azurefd.net` hostname.

## Next Steps

- Attach a `Microsoft.Network/frontDoorWebApplicationFirewallPolicies` resource in prevention mode.
- Enable Private Link on the origin and approve the private endpoint connection.
- Add a custom domain with a managed TLS certificate.
- Enable caching rules for static content on appropriate route patterns.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cdn-profile 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-cdn-profile/azurerm/0.3.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/front-door-private-link/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cdn/profile 0.20.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cdn/profile/0.20.0/avm/res/cdn/profile). Front Door waits 60 seconds for the origin response when the starter omits the timeout.
