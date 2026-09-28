# Architecture — Azure OpenAI with APIM Token Throttling

## Design Goals

| Goal | Mechanism |
|---|---|
| Secure API key management | Key Vault named value + APIM managed identity |
| Token throttling | `azure-openai-token-limit` policy (10K TPM/subscription) |
| Call rate limiting | `rate-limit-by-key` policy (60 calls/min/subscription) |
| Remaining token visibility | `x-remaining-tokens` response header |
| Full audit trail | APIM GatewayLogs + OpenAI Audit logs → Log Analytics |

## Gateway Architecture

```
Client Applications
        │
        │ HTTPS (subscription key optional)
        ▼
┌────────────────────────────────────────────────────┐
│  Azure API Management                              │
│  apim-<project>-<env>                              │
│                                                    │
│  Inbound policies:                                 │
│  1. set-header api-key (from Key Vault)            │
│  2. rate-limit-by-key: 60 calls/min/subscription   │
│  3. azure-openai-token-limit: 10K TPM/subscription │
│                                                    │
│  Outbound:                                         │
│  4. x-remaining-tokens header injected             │
└──────────────────────────┬─────────────────────────┘
                           │ HTTPS (injected API key)
                           ▼
              ┌─────────────────────────┐
              │  Azure OpenAI S0        │
              │  oai-<project>-<env>    │
              │  GPT-4 deployment       │
              │  30K TPM capacity       │
              └─────────────────────────┘
                           │
              ┌────────────▼────────────┐
              │  Key Vault              │
              │  openai-api-key secret  │
              │  APIM MI → Secrets User │
              └─────────────────────────┘
```

## Policy Execution Order

| Step | Policy | Effect |
|---|---|---|
| 1 | `set-header api-key` | Injects OpenAI API key from KV |
| 2 | `rate-limit-by-key` | Blocks if > 60 calls/min per subscription |
| 3 | `azure-openai-token-limit` | Blocks if > 10K tokens/min (prompt estimation) |
| 4 | `set-header x-remaining-tokens` | Adds remaining TPM budget to response |

## Scaling to Production

| Concern | Recommendation |
|---|---|
| APIM SKU | Upgrade Developer → Standard for 99.9% SLA |
| Multi-endpoint load balancing | Use APIM backend pool with retry policies |
| PTU + PAYG hybrid | Add circuit breaker policy on 429 responses |
| Private access | Add VNet integration + private endpoint |

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags.
