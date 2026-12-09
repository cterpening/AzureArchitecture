# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

data "azurerm_subscription" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azuread_group" "privileged_admins" {
  display_name     = "grp-${var.project_name}-privileged-admins"
  security_enabled = true
  description      = "Privileged access group for separately approved PIM eligibility"
}

resource "azuread_group" "readonly_users" {
  display_name     = "grp-${var.project_name}-readonly-users"
  security_enabled = true
  description      = "Members have permanent Reader access"
}

resource "azurerm_role_assignment" "readonly_reader" {
  scope                = azurerm_resource_group.main.id
  role_definition_name = "Reader"
  principal_id         = azuread_group.readonly_users.object_id
}

resource "azurerm_policy_definition" "require_environment_tag" {
  name         = "require-environment-tag-${local.resource_suffix}"
  policy_type  = "Custom"
  mode         = "Indexed"
  display_name = "Require Environment tag on resources"
  description  = "Requires an Environment tag on resources that support tags and location"

  metadata = jsonencode({
    category = "Tags"
    version  = "1.0.0"
  })

  policy_rule = jsonencode({
    if = {
      field  = "tags['Environment']"
      exists = "false"
    }
    then = {
      effect = "Deny"
    }
  })
}

resource "azurerm_resource_group_policy_assignment" "environment_tag" {
  name                 = "require-env-tag-${local.resource_suffix}"
  resource_group_id    = azurerm_resource_group.main.id
  policy_definition_id = azurerm_policy_definition.require_environment_tag.id
  description          = "Deny resources without Environment tag"
  display_name         = "Require Environment tag"
}
