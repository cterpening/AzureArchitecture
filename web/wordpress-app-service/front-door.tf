resource "azurerm_cdn_frontdoor_profile" "site" {
  count               = var.enable_front_door ? 1 : 0
  name                = "afd-${local.name}"
  resource_group_name = local.group
  sku_name            = "Premium_AzureFrontDoor"
  tags                = local.tags
}
resource "azurerm_cdn_frontdoor_endpoint" "site" {
  count                    = var.enable_front_door ? 1 : 0
  name                     = "wp-${local.name}"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.site[0].id
  tags                     = local.tags
}
resource "azurerm_cdn_frontdoor_origin_group" "site" {
  count                    = var.enable_front_door ? 1 : 0
  name                     = "wordpress"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.site[0].id
  load_balancing {}
}
resource "azurerm_cdn_frontdoor_origin" "site" {
  count                          = var.enable_front_door ? 1 : 0
  name                           = "app"
  cdn_frontdoor_origin_group_id  = azurerm_cdn_frontdoor_origin_group.site[0].id
  host_name                      = azurerm_linux_web_app.site.default_hostname
  origin_host_header             = azurerm_linux_web_app.site.default_hostname
  certificate_name_check_enabled = true
  private_link {
    location               = local.location
    private_link_target_id = azurerm_linux_web_app.site.id
    target_type            = "sites"
    request_message        = "WordPress Front Door origin"
  }
}
resource "azurerm_cdn_frontdoor_firewall_policy" "site" {
  count               = var.enable_front_door ? 1 : 0
  name                = "waf${local.name}"
  resource_group_name = local.group
  sku_name            = "Premium_AzureFrontDoor"
  enabled             = true
  mode                = "Prevention"
  custom_rule {
    name     = "RestrictWordPressAdmin"
    enabled  = true
    priority = 10
    type     = "MatchRule"
    action   = "Block"
    match_condition {
      match_variable = "RequestUri"
      operator       = "Contains"
      match_values   = ["/wp-admin", "/wp-login.php"]
      transforms     = ["UrlDecode", "Lowercase"]
    }
    dynamic "match_condition" {
      for_each = length(var.edge_admin_cidrs) == 0 ? [] : [var.edge_admin_cidrs]
      content {
        match_variable     = "SocketAddr"
        operator           = "IPMatch"
        negation_condition = true
        match_values       = match_condition.value
      }
    }
  }
  managed_rule {
    type    = "Microsoft_DefaultRuleSet"
    version = "2.1"
    action  = "Block"
  }
  tags = local.tags
}
resource "azurerm_cdn_frontdoor_security_policy" "site" {
  count                    = var.enable_front_door ? 1 : 0
  name                     = "wordpress-waf"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.site[0].id
  security_policies {
    firewall {
      cdn_frontdoor_firewall_policy_id = azurerm_cdn_frontdoor_firewall_policy.site[0].id
      association {
        domain { cdn_frontdoor_domain_id = azurerm_cdn_frontdoor_endpoint.site[0].id }
        patterns_to_match = ["/*"]
      }
    }
  }
}
resource "azurerm_cdn_frontdoor_route" "site" {
  count                         = var.enable_front_door ? 1 : 0
  name                          = "wordpress"
  cdn_frontdoor_endpoint_id     = azurerm_cdn_frontdoor_endpoint.site[0].id
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.site[0].id
  cdn_frontdoor_origin_ids      = [azurerm_cdn_frontdoor_origin.site[0].id]
  patterns_to_match             = ["/*"]
  supported_protocols           = ["Http", "Https"]
  forwarding_protocol           = "HttpsOnly"
  https_redirect_enabled        = true
  link_to_default_domain        = true
  depends_on                    = [azurerm_cdn_frontdoor_security_policy.site]
}
