# API Gateway with Application Gateway - Examples

This directory contains practical examples for configuring and operating the API Gateway with Application Gateway solution.

## Contents

1. [SSL / HTTPS Configuration](#ssl--https-configuration)
2. [Backend Configuration Examples](#backend-configuration-examples)
3. [Routing Rule Examples](#routing-rule-examples)
4. [WAF Configuration Examples](#waf-configuration-examples)
5. [APIM Policy Examples](#apim-policy-examples)
6. [Monitoring and Troubleshooting](#monitoring-and-troubleshooting)

---

## SSL / HTTPS Configuration

The base template uses HTTP only. To enable HTTPS, you need a PFX certificate. Here is the full wiring in Terraform.

### Step 1 — Upload Certificate to Key Vault

```bash
az keyvault certificate import \
  --vault-name <kv-name> \
  --name my-api-cert \
  --file my-cert.pfx \
  --password <pfx-password>
```

### Step 2 — Add SSL Certificate Block to `app-gateway.tf`

```hcl
ssl_certificate {
  name                = "my-api-cert"
  key_vault_secret_id = data.azurerm_key_vault_certificate.cert.secret_id
}

data "azurerm_key_vault_certificate" "cert" {
  name         = "my-api-cert"
  key_vault_id = azurerm_key_vault.main.id
}
```

### Step 3 — Replace the HTTP Listener with an HTTPS Listener

```hcl
http_listener {
  name                           = "https-listener"
  frontend_ip_configuration_name = "appgw-frontend-ip"
  frontend_port_name             = "frontend-https-port"
  protocol                       = "Https"
  ssl_certificate_name           = "my-api-cert"
}

request_routing_rule {
  name                       = "https-routing-rule"
  rule_type                  = "Basic"
  priority                   = 100
  http_listener_name         = "https-listener"
  backend_address_pool_name  = "apim-backend-pool"
  backend_http_settings_name = "apim-backend-settings"
}
```

### Optional — HTTP → HTTPS Redirect

```hcl
http_listener {
  name                           = "http-listener"
  frontend_ip_configuration_name = "appgw-frontend-ip"
  frontend_port_name             = "frontend-http-port"
  protocol                       = "Http"
}

redirect_configuration {
  name                 = "http-to-https-redirect"
  redirect_type        = "Permanent"
  target_listener_name = "https-listener"
  include_path         = true
  include_query_string = true
}

request_routing_rule {
  name                        = "http-redirect-rule"
  rule_type                   = "Basic"
  priority                    = 200
  http_listener_name          = "http-listener"
  redirect_configuration_name = "http-to-https-redirect"
}
```

---

## Backend Configuration Examples

### Adding a Single Backend Pool

**Terraform**:
```hcl
resource "azurerm_application_gateway_backend_address_pool" "api" {
  name                   = "api-backend-pool"
  application_gateway_id = azurerm_application_gateway.main.id
  fqdns                  = ["api.contoso.com"]
}
```

**Bicep**:
```bicep
{
  name: 'api-backend-pool'
  properties: {
    backendAddresses: [
      { fqdn: 'api.contoso.com' }
    ]
  }
}
```

### Multiple Backend Pools

```hcl
resource "azurerm_application_gateway_backend_address_pool" "users" {
  name                   = "users-backend-pool"
  application_gateway_id = azurerm_application_gateway.main.id
  fqdns                  = ["users-api.contoso.com"]
}

resource "azurerm_application_gateway_backend_address_pool" "orders" {
  name                   = "orders-backend-pool"
  application_gateway_id = azurerm_application_gateway.main.id
  fqdns                  = ["orders-api.contoso.com"]
}

resource "azurerm_application_gateway_backend_address_pool" "products" {
  name                   = "products-backend-pool"
  application_gateway_id = azurerm_application_gateway.main.id
  fqdns                  = ["products-api.contoso.com"]
}
```

### Backend Pool with Custom Health Probe

```hcl
resource "azurerm_application_gateway_probe" "api" {
  name                   = "api-health-probe"
  application_gateway_id = azurerm_application_gateway.main.id
  protocol               = "Https"
  host                   = "api.contoso.com"
  path                   = "/health"
  interval               = 30
  timeout                = 10
  unhealthy_threshold    = 3
  match {
    status_code = ["200-399"]
  }
}
```

---

## Routing Rule Examples

### Path-Based Routing

```hcl
resource "azurerm_application_gateway_url_path_map" "main" {
  name                               = "path-based-routing"
  application_gateway_id             = azurerm_application_gateway.main.id
  default_backend_address_pool_name  = "api-backend-pool"
  default_backend_http_settings_name = "api-backend-settings"

  path_rule {
    name                       = "users-rule"
    paths                      = ["/api/users/*"]
    backend_address_pool_name  = "users-backend-pool"
    backend_http_settings_name = "api-backend-settings"
  }

  path_rule {
    name                       = "orders-rule"
    paths                      = ["/api/orders/*"]
    backend_address_pool_name  = "orders-backend-pool"
    backend_http_settings_name = "api-backend-settings"
  }

  path_rule {
    name                       = "products-rule"
    paths                      = ["/api/products/*"]
    backend_address_pool_name  = "products-backend-pool"
    backend_http_settings_name = "api-backend-settings"
  }
}
```

### Host-Based Routing

```hcl
http_listener {
  name                           = "users-listener"
  frontend_ip_configuration_name = "appgw-frontend-ip"
  frontend_port_name             = "frontend-https-port"
  protocol                       = "Https"
  ssl_certificate_name           = "my-api-cert"
  host_names                     = ["users.api.contoso.com"]
}

request_routing_rule {
  name                       = "users-rule"
  rule_type                  = "Basic"
  priority                   = 110
  http_listener_name         = "users-listener"
  backend_address_pool_name  = "users-backend-pool"
  backend_http_settings_name = "api-backend-settings"
}
```

### Multi-Site Routing

```hcl
# Production listener
http_listener {
  name                           = "prod-listener"
  frontend_ip_configuration_name = "appgw-frontend-ip"
  frontend_port_name             = "frontend-https-port"
  protocol                       = "Https"
  ssl_certificate_name           = "my-api-cert"
  host_names                     = ["api.contoso.com"]
}

# Staging listener
http_listener {
  name                           = "staging-listener"
  frontend_ip_configuration_name = "appgw-frontend-ip"
  frontend_port_name             = "frontend-https-port"
  protocol                       = "Https"
  ssl_certificate_name           = "my-api-cert"
  host_names                     = ["staging-api.contoso.com"]
}
```

---

## WAF Configuration Examples

### Detection Mode (for initial tuning)

```hcl
waf_configuration {
  enabled          = true
  firewall_mode    = "Detection"
  rule_set_type    = "OWASP"
  rule_set_version = "3.2"
}
```

### Prevention Mode (production)

```hcl
waf_configuration {
  enabled                  = true
  firewall_mode            = "Prevention"
  rule_set_type            = "OWASP"
  rule_set_version         = "3.2"
  file_upload_limit_mb     = 100
  max_request_body_size_kb = 128
}
```

### WAF Exclusions for False Positives

```hcl
waf_configuration {
  enabled          = true
  firewall_mode    = "Prevention"
  rule_set_type    = "OWASP"
  rule_set_version = "3.2"

  exclusion {
    match_variable          = "RequestHeaderNames"
    selector                = "User-Agent"
    selector_match_operator = "Equals"
  }

  exclusion {
    match_variable          = "RequestCookieNames"
    selector                = "session_id"
    selector_match_operator = "StartsWith"
  }
}
```

### KQL: WAF Blocks in Last 24 Hours

```kusto
AzureDiagnostics
| where Category == "ApplicationGatewayFirewallLog"
| where action_s == "Blocked"
| where TimeGenerated > ago(24h)
| project TimeGenerated, clientIp_s, requestUri_s, ruleId_s, message_s, action_s
| order by TimeGenerated desc
```

---

## APIM Policy Examples

### Rate Limiting

```xml
<policies>
  <inbound>
    <rate-limit calls="100" renewal-period="60" />
    <rate-limit-by-key
      calls="10"
      renewal-period="60"
      counter-key="@(context.Request.Headers.GetValueOrDefault(&quot;Authorization&quot;))" />
  </inbound>
  <backend><base /></backend>
  <outbound><base /></outbound>
  <on-error><base /></on-error>
</policies>
```

### Backend Service Override

```xml
<policies>
  <inbound>
    <base />
    <set-backend-service base-url="https://api.contoso.com" />
  </inbound>
  <backend><base /></backend>
  <outbound><base /></outbound>
  <on-error><base /></on-error>
</policies>
```

### JWT Validation (Azure AD)

```xml
<policies>
  <inbound>
    <base />
    <validate-jwt
      header-name="Authorization"
      failed-validation-httpcode="401"
      failed-validation-error-message="Unauthorized">
      <openid-config url="https://login.microsoftonline.com/{tenant}/.well-known/openid-configuration" />
      <audiences>
        <audience>https://api.contoso.com</audience>
      </audiences>
      <issuers>
        <issuer>https://sts.windows.net/{tenant}/</issuer>
      </issuers>
    </validate-jwt>
  </inbound>
  <backend><base /></backend>
  <outbound><base /></outbound>
  <on-error><base /></on-error>
</policies>
```

### Request/Response Header Transformation

```xml
<policies>
  <inbound>
    <base />
    <set-header name="X-Client-Version" exists-action="override">
      <value>1.0</value>
    </set-header>
    <rewrite-uri template="/v2{path}" />
  </inbound>
  <backend><base /></backend>
  <outbound>
    <base />
    <set-header name="X-API-Version" exists-action="override">
      <value>1.0</value>
    </set-header>
  </outbound>
  <on-error><base /></on-error>
</policies>
```

### Import an OpenAPI Spec into APIM

```bash
# Import from URL
az apim api import \
  --resource-group <rg> \
  --service-name <apim-name> \
  --api-id users-api \
  --specification-format OpenApi \
  --specification-url https://api.contoso.com/openapi.json

# Import from file
az apim api import \
  --resource-group <rg> \
  --service-name <apim-name> \
  --api-id users-api \
  --specification-format OpenApi \
  --specification-path ./openapi.json
```

---

## Monitoring and Troubleshooting

### KQL: Application Gateway Access Logs

```kusto
// All requests in last hour
AzureDiagnostics
| where Category == "ApplicationGatewayAccessLog"
| where TimeGenerated > ago(1h)
| project TimeGenerated, clientIP_s, httpMethod_s, requestUri_s, httpStatus_d, responseTime_d
| order by TimeGenerated desc

// Slow requests (>1000 ms)
AzureDiagnostics
| where Category == "ApplicationGatewayPerformanceLog"
| where responseTime_d > 1000
| project TimeGenerated, instanceId_s, responseTime_d, backendResponseTime_d
| order by responseTime_d desc

// 4xx/5xx errors
AzureDiagnostics
| where Category == "ApplicationGatewayAccessLog"
| where httpStatus_d >= 400
| project TimeGenerated, clientIP_s, httpStatus_d, requestUri_s
| order by TimeGenerated desc
```

### KQL: APIM Gateway Logs

```kusto
// API calls by latency
AzureDiagnostics
| where ResourceType == "APIMANAGEMENTSERVICE"
| where operationName_s contains "GatewayLogs"
| project TimeGenerated, apiId_s, operationId_s, responseCode_d, totalTime_d
| order by totalTime_d desc

// Failed API calls
AzureDiagnostics
| where ResourceType == "APIMANAGEMENTSERVICE"
| where responseCode_d >= 400
| project TimeGenerated, apiId_s, clientIP_s, responseCode_d
| order by TimeGenerated desc
```

### Common CLI Commands

```bash
# Check Application Gateway health
az network application-gateway show \
  --resource-group <rg> \
  --name <appgw-name>

# Check backend health probes
az network application-gateway show-backend-health \
  --resource-group <rg> \
  --name <appgw-name>

# Check APIM status
az apim show \
  --resource-group <rg> \
  --name <apim-name>

# Check diagnostic settings on App Gateway
az monitor diagnostic-settings show \
  --resource-group <rg> \
  --resource-type Microsoft.Network/applicationGateways \
  --resource <appgw-name>
```

### Common Issues and Solutions

| Symptom | Likely Cause | Resolution |
|---------|-------------|------------|
| 502 Bad Gateway | Backend service unreachable | Check backend health probes; verify NSG rules; confirm backend is running |
| SSL certificate errors | Cert mismatch or expired | Verify cert uploaded to App Gateway; check expiration; confirm hostname matches |
| High latency | Capacity units saturated | Check CU utilization; enable auto-scale; review backend response times |
| WAF blocking legitimate traffic | False positive rule match | Switch to Detection mode; review firewall logs; add exclusions; switch back to Prevention |
| APIM connection failures | NSG or DNS misconfiguration | Verify NSG allows 443 to APIM subnet; check private DNS zone; confirm APIM VNet integration |

---

## Additional Resources

- [Application Gateway Documentation](https://learn.microsoft.com/en-us/azure/application-gateway/)
- [API Management Documentation](https://learn.microsoft.com/en-us/azure/api-management/)
- [WAF Tuning Guide](https://learn.microsoft.com/en-us/azure/web-application-firewall/ag/application-gateway-waf-configuration)
- [Kusto Query Language Reference](https://learn.microsoft.com/en-us/azure/data-explorer/kusto/query/)
