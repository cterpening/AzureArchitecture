# Architecture — Pattern #109: Azure Front Door + Private Link Origins

## Design Decisions

| Decision | Choice | Rationale |
|---|---|---|
| SKU | Premium_AzureFrontDoor | Only SKU supporting Private Link origins |
| Protocol policy | HTTPS-only + HTTP redirect | Enforces encryption in transit end-to-end |
| Origin protocol | HttpsOnly forwarding | No plaintext traffic on Microsoft backbone |
| Health probe method | HEAD (not GET) | Reduces origin load; no body payload |
| Certificate check | Enforced | Prevents host-header / SNI mismatch attacks |
| Diagnostics | Access + HealthProbe + WAF logs | Full observability baseline |

## Architecture Diagram

```
                         ┌──────────────────────────┐
  Client (HTTP/HTTPS)    │   Azure Front Door        │
  ─────────────────────► │   Premium Profile         │
                         │   (global anycast PoP)    │
                         │                           │
                         │  ┌─────────────────────┐  │
                         │  │  AFD Endpoint        │  │
                         │  │  *.azurefd.net       │  │
                         │  └─────────┬───────────┘  │
                         │            │ HTTPS only    │
                         │  ┌─────────▼───────────┐  │
                         │  │  Origin Group        │  │
                         │  │  health probe HEAD   │  │
                         │  │  /health every 100s  │  │
                         │  └─────────┬───────────┘  │
                         └────────────│──────────────┘
                                      │ HTTPS (backbone)
                              ┌───────▼────────┐
                              │  Origin         │
                              │  originHostName │
                              │  (public now /  │
                              │  Private Link   │
                              │  when enabled)  │
                              └────────────────┘

  Logs ──► Log Analytics Workspace (access, health probe, WAF)
```

## CAF Tags

| Tag | Value |
|---|---|
| `Project` | `<projectName>` |
| `Environment` | `<environment>` |
| `Owner` | `<owner>` |
| `CostCenter` | `<costCenter>` |
| `ManagedBy` | `Bicep` |
| `Pattern` | `front-door-private-link` |
