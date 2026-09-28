# Architecture: Azure API Management (Consumption SKU)

## Design Decisions

### Consumption vs Other SKUs
Consumption SKU is serverless — it scales to zero and charges per call. It is ideal for dev/test, low-volume, or event-driven APIs. For VNet injection, multi-region, or high-throughput workloads, use Standard or Premium.

### Rate Limiting Policy
The `rate-limit-by-key` policy limits each subscription key (or IP if no subscription) to 100 calls per 60-second window. This prevents abuse and ensures fair usage across consumers.

### System-Assigned Identity
APIM uses its system-assigned identity to securely fetch backend credentials from Key Vault, call secured backends, and write to Log Analytics — no stored secrets in policy XML.

## Gateway Pipeline

```
Client Request
   │  Header: Ocp-Apim-Subscription-Key: <key>
   │
   ▼
APIM Gateway (apim-apim-dev.azure-api.net)
   │
   ├─ [Inbound]
   │   ├─ Validate subscription key
   │   ├─ rate-limit-by-key (100/60s)
   │   └─ set-header X-Forwarded-For
   │
   ├─ [Backend]
   │   └─ Forward to https://httpbin.org/get
   │
   ├─ [Outbound]
   │   └─ (no transformations)
   │
   └─ Response to Client
```

## Policy XML

```xml
<policies>
  <inbound>
    <base />
    <rate-limit-by-key
      calls="100"
      renewal-period="60"
      counter-key="@(context.Subscription?.Key ?? context.Request.IpAddress)" />
    <set-header name="X-Forwarded-For" exists-action="override">
      <value>@(context.Request.IpAddress)</value>
    </set-header>
  </inbound>
  <backend>
    <base />
  </backend>
  <outbound>
    <base />
  </outbound>
  <on-error>
    <base />
  </on-error>
</policies>
```

## Security Architecture

| Control | Implementation |
|---|---|
| Consumer auth | Subscription key (header: `Ocp-Apim-Subscription-Key`) |
| Rate limiting | 100 calls/60s per subscription/IP |
| Backend identity | System-assigned managed identity |
| Encryption | HTTPS enforced; HTTP disabled |
| CAF tagging | All 6 mandatory tags applied |

## Extending with OAuth2

```xml
<inbound>
  <base />
  <validate-jwt header-name="Authorization" failed-validation-httpcode="401">
    <openid-config url="https://login.microsoftonline.com/{tenant-id}/.well-known/openid-configuration" />
    <audiences>
      <audience>api://{apim-client-id}</audience>
    </audiences>
  </validate-jwt>
</inbound>
```
