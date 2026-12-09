locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-app-gateway-waf-v2-${var.environment}"
  log_analytics_name  = "log-app-gateway-waf-v2-${var.environment}"
  identity_name       = "id-app-gateway-waf-v2-${var.environment}"

  resource_suffix = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)

  # Internal reference names
  gateway_ip_config_name     = "gw-ip-config"
  frontend_ip_config_name    = "fe-ip-config"
  frontend_port_http_name    = "fe-port-80"
  frontend_port_https_name   = "fe-port-443"
  backend_pool_name          = "default-backend"
  backend_http_settings_name = "default-http-settings"
  http_listener_name         = "http-listener"
  request_routing_rule_name  = "http-routing-rule"
}
