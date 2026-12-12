terraform {
  required_version = ">= 1.11"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
    azapi   = { source = "Azure/azapi", version = "= 2.14.0" }
  }
}
provider "azurerm" {
  features {}
}
provider "azapi" {}
variable "prefix" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,24}$", var.prefix))
    error_message = "Use a 3-25 character lowercase resource prefix."
  }
}
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "workspace_name" { type = string }
variable "automation_name" { type = string }
variable "storage_name" { type = string }
variable "principals" {
  type = object({ subject = string, approvers = string, application = string, sentinel = string })
  validation {
    condition     = length(distinct([for oid in values(var.principals) : lower(oid)])) == 4 && alltrue([for oid in values(var.principals) : can(regex("(?i)^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$", oid))])
    error_message = "Supply distinct Entra object IDs for the pilot subject, approvers, app and Sentinel service."
  }
}
variable "enable_rule" {
  type    = bool
  default = false
}
variable "rule_order" {
  type    = number
  default = 100
  validation {
    condition     = var.rule_order >= 1 && var.rule_order <= 1000 && var.rule_order == floor(var.rule_order)
    error_message = "Use an integer rule order from 1 through 1000."
  }
}
variable "owner" { type = string }
variable "cost_center" { type = string }
variable "environment" { type = string }
data "azurerm_client_config" "current" {}
data "azurerm_automation_account" "parent" {
  name                = var.automation_name
  resource_group_name = var.resource_group_name
}
locals {
  rg                = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/resourceGroups/${var.resource_group_name}"
  workspace         = "${local.rg}/providers/Microsoft.OperationalInsights/workspaces/${var.workspace_name}"
  automation        = "${local.rg}/providers/Microsoft.Automation/automationAccounts/${var.automation_name}"
  storage           = "${local.rg}/providers/Microsoft.Storage/storageAccounts/${var.storage_name}"
  account_principal = data.azurerm_automation_account.parent.identity[0].principal_id
  connector         = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/providers/Microsoft.Web/locations/${var.location}/managedApis/azuresentinel"
  release           = jsondecode(file("${path.module}/../release.json"))
  roles             = jsondecode(file("${path.module}/../roles.json"))
  tags              = { Environment = var.environment, Owner = var.owner, Workload = "sentinel-pilot-response", ManagedBy = "Terraform", CostCenter = var.cost_center, DataClassification = "Restricted" }
}
resource "azurerm_storage_container" "case_data" {
  for_each              = toset(["approvals", "blocks", "receipts"])
  name                  = each.key
  storage_account_id    = local.storage
  container_access_type = "private"
}
resource "azapi_resource" "runtime" {
  type      = "Microsoft.Automation/automationAccounts/runtimeEnvironments@2024-10-23"
  parent_id = local.automation
  name      = "${var.prefix}-ps74"
  location  = var.location
  tags      = local.tags
  body      = { properties = { runtime = { language = "PowerShell", version = "7.4" } } }
}
resource "azapi_resource" "runbook" {
  type      = "Microsoft.Automation/automationAccounts/runbooks@2024-10-23"
  parent_id = local.automation
  name      = "${var.prefix}-response"
  location  = var.location
  tags      = local.tags
  body = { properties = {
    runbookType        = "PowerShell", runtimeEnvironment = azapi_resource.runtime.name,
    logVerbose         = false, logProgress = false,
    publishContentLink = { uri = local.release.uri, contentHash = { algorithm = "SHA256", value = local.release.sha256 } }
  } }
}
resource "azapi_resource" "connection" {
  # The published Sentinel connector requires parameterValueType for managed identity.
  # The 2016-06-01 API connection schema omits this live property.
  schema_validation_enabled = false
  type                      = "Microsoft.Web/connections@2016-06-01"
  parent_id                 = local.rg
  name                      = "${var.prefix}-sentinel"
  location                  = var.location
  tags                      = local.tags
  body                      = { properties = { displayName = "${var.prefix}-sentinel", parameterValueType = "Alternative", api = { id = local.connector } } }
}
resource "azapi_resource" "playbook" {
  type      = "Microsoft.Logic/workflows@2019-05-01"
  parent_id = local.rg
  name      = "${var.prefix}-response"
  location  = var.location
  tags      = local.tags
  identity { type = "SystemAssigned" }
  body = { properties = {
    state = "Enabled", definition = jsondecode(file("${path.module}/../workflow.json")),
    parameters = {
      "$connections" = { value = { azuresentinel = { connectionId = azapi_resource.connection.id, connectionName = azapi_resource.connection.name,
      id = local.connector, connectionProperties = { authentication = { type = "ManagedServiceIdentity" } } } } }
      workspaceId    = { value = local.workspace }, automationId = { value = local.automation }, subjectId = { value = var.principals.subject }
      storageAccount = { value = var.storage_name }, runbookName = { value = azapi_resource.runbook.name }
    }
  } }
}
locals {
  container_ids      = { for name, c in azurerm_storage_container.case_data : name => "${local.storage}/blobServices/default/containers/${c.name}" }
  playbook_principal = azapi_resource.playbook.identity[0].principal_id
  grants = {
    read_approval  = { scope = local.container_ids.approvals, principal = local.account_principal, role = local.roles.blobReader, kind = "ServicePrincipal" }
    apply_block    = { scope = local.container_ids.blocks, principal = local.account_principal, role = local.roles.blobWriter, kind = "ServicePrincipal" }
    write_evidence = { scope = local.container_ids.receipts, principal = local.account_principal, role = local.roles.blobWriter, kind = "ServicePrincipal" }
    approve        = { scope = local.container_ids.approvals, principal = var.principals.approvers, role = local.roles.blobWriter, kind = "Group" }
    check_access   = { scope = local.container_ids.blocks, principal = var.principals.application, role = local.roles.blobReader, kind = "ServicePrincipal" }
    read_incident  = { scope = local.workspace, principal = local.playbook_principal, role = local.roles.sentinelReader, kind = "ServicePrincipal" }
    start_job      = { scope = local.automation, principal = local.playbook_principal, role = local.roles.jobOperator, kind = "ServicePrincipal" }
    read_runbook   = { scope = azapi_resource.runbook.id, principal = local.playbook_principal, role = local.roles.runbookOperator, kind = "ServicePrincipal" }
    start_playbook = { scope = local.rg, principal = var.principals.sentinel, role = local.roles.automationContributor, kind = "ServicePrincipal" }
  }
}
resource "azurerm_role_assignment" "pilot" {
  for_each           = local.grants
  scope              = each.value.scope
  principal_id       = each.value.principal
  principal_type     = each.value.kind
  role_definition_id = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/providers/Microsoft.Authorization/roleDefinitions/${each.value.role}"
}
resource "azapi_resource" "automation_rule" {
  type      = "Microsoft.SecurityInsights/automationRules@2024-03-01"
  parent_id = local.workspace
  name      = uuidv5("url", "${lower(local.workspace)}/${var.prefix}/pilot-incident-created")
  body = { properties = {
    displayName = "${var.prefix} pilot incident response", order = var.rule_order
    triggeringLogic = { isEnabled = var.enable_rule, triggersOn = "Incidents", triggersWhen = "Created", conditions = [{
      conditionType = "Property", conditionProperties = { propertyName = "IncidentTitle", operator = "Equals", propertyValues = ["Approved pilot access drill"] }
    }] }
    actions = [{ order = 1, actionType = "RunPlaybook", actionConfiguration = { logicAppResourceId = azapi_resource.playbook.id, tenantId = data.azurerm_client_config.current.tenant_id } }]
  } }
  depends_on = [azurerm_role_assignment.pilot]
}
output "rule_id" { value = azapi_resource.automation_rule.id }
output "playbook_name" { value = azapi_resource.playbook.name }

resource "azurerm_monitor_diagnostic_setting" "workflow" {
  name                       = "${var.prefix}-workflow"
  target_resource_id         = azapi_resource.playbook.id
  log_analytics_workspace_id = local.workspace
  enabled_log { category = "WorkflowRuntime" }
}
