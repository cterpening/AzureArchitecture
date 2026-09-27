# Architecture — Azure Front Door + WAF Global Ingress

## Design Goals

| Goal | Mechanism |
|---|---|
| Global performance | Azure Front Door Premium anycast routing |
| Application protection | WAF Prevention mode, DRS 2.1, BotManager 1.0 |
| HTTPS enforcement | Front Door redirect + App Service httpsOnly |
| Observability | Access logs + WAF firewall logs → Log Analytics |
| API rate limiting | Custom Front Door WAF rule (100 req/min) |

## Component Diagram

```
Internet
   │
   ▼
┌────────────────────────────────────────────┐
│         Azure Front Door Premium           │
│  ┌──────────────────────────────────────┐  │
│  │  WAF Policy (Prevention)             │  │
│  │  - DefaultRuleSet 2.1 (OWASP Top-10) │  │
│  │  - BotManagerRuleSet 1.0             │  │
│  │  - Custom: API rate-limit 100/min    │  │
│  └──────────────────────────────────────┘  │
│  Endpoint: fde-<project>-*.z01.azurefd.net │
└──────────────────┬─────────────────────────┘
                   │ HTTPS forwarding only
                   ▼
         ┌─────────────────┐
         │  Origin Group   │
         │  HEAD /health   │
         │  30s probe      │
         └────────┬────────┘
                  ▼
         ┌─────────────────┐
         │  App Service    │
         │  Linux Node 18  │
         │  HTTPS-only     │
         └────────┬────────┘
                  │
         ┌────────▼────────┐
         │ App Insights    │
         │ + Log Analytics │
         └─────────────────┘
```

## WAF Rule Hierarchy

1. Custom rules (priority 100) — evaluated first
   - `RateLimitAPI`: 100 req/min for `/api/*` paths
2. Managed — DefaultRuleSet 2.1 (OWASP top-10 equivalent)
3. Managed — BotManagerRuleSet 1.0

## Routing

| Pattern | Protocol | Redirect |
|---|---|---|
| `/*` | Http + Https | Http → Https |
| Origin | Https-only | — |

## Diagnostic Coverage

| Resource | Log Categories |
|---|---|
| Front Door | `FrontDoorAccessLog`, `FrontDoorWebApplicationFirewallLog` |
| App Service | `AppServiceHTTPLogs` |

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags.
