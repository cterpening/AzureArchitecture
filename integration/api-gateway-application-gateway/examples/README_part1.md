# API Gateway with Application Gateway - Examples

This directory contains practical examples for configuring and operating the API Gateway with Application Gateway solution.

## Contents

1. [Backend Configuration Examples](#backend-configuration-examples)
2. [Routing Rule Examples](#routing-rule-examples)
3. [WAF Configuration Examples](#waf-configuration-examples)
4. [APIM Configuration Examples](#apim-configuration-examples)
5. [Monitoring and Troubleshooting](#monitoring-and-troubleshooting)

## Backend Configuration Examples

### Adding a Single Backend Pool

**Terraform**:
```hcl
resource "azurerm_application_gateway_backend_address_pool" "api" {
  name                = "api-backend-pool"
  application_gateway_id = azurerm_application_gateway.main.id
  fqdns               = ["api.contoso.com"]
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
# User Service Pool
resource "azurerm_application_gateway_backend_address_pool" "users" {
  name = "users-backend-pool"
  application_gateway_id = azurerm_application_gateway.main.id
  fqdns = ["users-api.contoso.com"]
}

# Order Service Pool
resource "azurerm_application_gateway_backend_address_pool" "orders" {
  name = "orders-backend-pool"
  application_gateway_id = azurerm_application_gateway.main.id
  fqdns = ["orders-api.contoso.com"]
}

# Product Service Pool
resource "azurerm_application_gateway_backend_address_pool" "products" {
  name = "products-backend-pool"
  application_gateway_id = azurerm_application_gateway.main.id
  fqdns = ["products-api.contoso.com"]
}
```

### Backend Pool with Health Probe

```hcl
resource "azurerm_application_gateway_probe" "api" {
  name                = "api-health-probe"
  application_gateway_id = azurerm_application_gateway.main.id
  protocol            = "Https"
  host                = "api.contoso.com"
  path                = "/health"
  interval            = 30
  timeout             = 10
  unhealthy_threshold = 3
  match {
    status_code = ["200-399"]
  }
}
```

## Routing Rule Examples

### Path-Based Routing

```hcl
resource "azurerm_application_gateway_url_path_map" "main" {
  name = "path-based-routing"
  application_gateway_id = azurerm_application_gateway.main.id
  default_backend_address_pool_name = "api-backend-pool"
  default_backend_http_settings_name = "api-backend-settings"

  path_rule {
    name = "users-rule"
    paths = ["/api/users/*"]
    backend_address_pool_name = "users-backend-pool"
    backend_http_settings_name = "api-backend-settings"
  }

  path_rule {
    name = "orders-rule"
    paths = ["/api/orders/*"]
    backend_address_pool_name = "orders-backend-pool"
    backend_http_settings_name = "api-backend-settings"
  }

  path_rule {
    name = "products-rule"
    paths = ["/api/products/*"]
    backend_address_pool_name = "products-backend-pool"
    backend_http_settings_name = "api-backend-settings"
  }
}
```

### Host-Based Routing

```hcl
resource "azurerm_application_gateway_http_listener" "users" {
  name = "users-listener"
  application_gateway_id = azurerm_application_gateway.main.id
  frontend_ip_configuration_name = "appgw-frontend-ip"
  frontend_port_name = "frontend-https-port"
  protocol = "Https"
  host_names = ["users.api.contoso.com"]
}

resource "azurerm_application_gateway_request_routing_rule" "users" {
  name = "users-rule"
  application_gateway_id = azurerm_application_gateway.main.id
  rule_type = "Basic"
  http_listener_name = "users-listener"
  backend_address_pool_name = "users-backend-pool"
  backend_http_settings_name = "api-backend-settings"
}
```

### Multi-Site Routing

```hcl
# Production Site
resource "azurerm_application_gateway_http_listener" "prod" {
  name = "prod-listener"
  application_gateway_id = azurerm_application_gateway.main.id
  frontend_ip_configuration_name = "appgw-frontend-ip"
  frontend_port_name = "frontend-https-port"
  protocol = "Https"
  host_names = ["api.contoso.com"]
}

# Staging Site
resource "azurerm_application_gateway_http_listener" "staging" {
  name = "staging-listener"
  application_gateway_id = azurerm_application_gateway.main.id
  frontend_ip_configuration_name = "appgw-frontend-ip"
  frontend_port_name = "frontend-https-port"
  protocol = "Https"
  host_names = ["staging-api.contoso.com"]
}
```

## WAF Configuration Examples

### Enable Detection Mode (Testing)

```hcl
waf_configuration {
  enabled       = true
  firewall_mode = "Detection"
  rule_set_type = "OWASP"
  rule_set_version = "3.2"
}
```

### Enable Prevention Mode (Production)

```hcl
waf_configuration {
  enabled       = true
  firewall_mode = "Prevention"
  rule_set_type = "OWASP"
  rule_set_version = "3.2"
  file_upload_limit_mb = 100
  max_request_body_size_kb = 128
}
```

### Exclude Paths from WAF

```hcl
waf_configuration {
  enabled = true
  firewall_mode = "Prevention"
  rule_set_type = "OWASP"
  rule_set_version = "3.2"
  
  exclusion {
    match_variable = "RequestHeaderNames"
    selector = "User-Agent"
    selector_match_operator = "Equals"
    negation = false
  }
  
  exclusion {
    match_variable = "RequestCookieNames"
    selector = "session_id"
    selector_match_operator = "StartsWith"
    negation = false
  }
}
```

### Monitoring WAF Logs

```kusto
# KQL Query: Show all WAF blocks in last 24 hours
AzureDiagnostics
| where Category == "ApplicationGatewayFirewallLog"
| where action_s == "Blocked"
| where TimeGenerated > ago(24h)
| project TimeGenerated, clientIp_s, requestUri_s, ruleId_s, message_s, action_s
| order by TimeGenerated desc
```

## APIM Configuration Examples

### Import OpenAPI Specification

```bash
# Import from URL
az apim api import-method \
  --resource-group <rg> \
  --service-name <apim-name> \
  --api-id users-api \
  --specification-format OpenApi \
  --specification-url https://api.contoso.com/openapi.json

# Import from file
az apim api import-method \
  --resource-group <rg> \
  --service-name <apim-name> \
  --api-id users-api \
  --specification-format OpenApi \
  --specification-path ./openapi.json
```

### Create API Policy for Rate Limiting

```xml
<policies>
  <inbound>
    <rate-limit calls="100" renewal-period="60" />
    <rate-limit-by-key 
      calls="10" 
      renewal-period="60" 
      counter-key="@(context.Request.Headers.GetValueOrDefault("Authorization"))" />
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

### Add Backend Service

```xml
<policies>
  <inbound>
    <base />
    <set-backend-service 
      base-url="https://api.contoso.com" />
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

### Authentication and Authorization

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
    <check-header name="Subscription-Key" failed-check-httpcode="403" />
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

### Request/Response Transformation

```xml
<policies>
  <inbound>
    <base />
    <set-header name="X-Client-Version" exists-action="override">
      <value>1.0</value>
    </set-header>
    <rewrite-uri template="/v2{path}" />
  </inbound>
  <backend>
    <base />
  </backend>
  <outbound>
    <base />
    <set-header name="X-API-Version" exists-action="override">
      <value>1.0</value>
    </set-header>
  </outbound>
  <on-error>
    <base />
  </on-error>
</policies>
```

## Monitoring and Troubleshooting

### Query Application Gateway Logs

```kusto
# Show all requests in last hour
AzureDiagnostics
| where Category == "ApplicationGatewayAccessLog"
| where TimeGenerated > ago(1h)
| project TimeGenerated, clientIP_s, httpMethod_s, requestUri_s, httpStatus_d, responseTime_d
| order by TimeGenerated desc

# Show slow requests (>1000ms)
AzureDiagnostics
| where Category == "ApplicationGatewayPerformanceLog"
| where responseTime_d > 1000
| project TimeGenerated, instanceId_s, responseTime_d, backendResponseTime_d
| order by responseTime_d desc

# Show failed requests
AzureDiagnostics
| where Category == "ApplicationGatewayAccessLog"
| where httpStatus_d >= 400
| project TimeGenerated, clientIP_s, httpStatus_d, requestUri_s
| order by TimeGenerated desc
```

### Query APIM Logs

```kusto
# Show API calls with latency
AzureDiagnostics
| where ResourceType == "APIMANA