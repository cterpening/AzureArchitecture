variable "aws_federation" {
  description = "Optional single-account AWS SAML pilot. Prepare the assignment-required enterprise app and its dedicated role first."
  type = object({
    application_id   = string
    assigned_user_id = string
    excluded_user_id = string
    aws_account_id   = string
  })
  default = null
  validation {
    condition = var.aws_federation == null ? true : (
      can(regex("^[0-9]{12}$", var.aws_federation.aws_account_id)) &&
      alltrue([for id in [var.aws_federation.application_id, var.aws_federation.assigned_user_id, var.aws_federation.excluded_user_id] : can(regex("(?i)^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$", id))]) &&
      lower(var.aws_federation.assigned_user_id) != lower(var.aws_federation.excluded_user_id)
    )
    error_message = "Supply a twelve-digit AWS account ID, application ID and two distinct Entra user object IDs."
  }
}
data "azuread_service_principal" "aws" {
  count     = var.aws_federation == null ? 0 : 1
  client_id = var.aws_federation.application_id
}
locals {
  aws_role_value = var.aws_federation == null ? "" : "arn:aws:iam::${var.aws_federation.aws_account_id}:role/EntraFederationWitness,arn:aws:iam::${var.aws_federation.aws_account_id}:saml-provider/EntraPilot"
  aws_app_roles  = flatten([for sp in data.azuread_service_principal.aws : [for role in sp.app_roles : role.id if role.value == local.aws_role_value && role.enabled && contains(role.allowed_member_types, "User")]])
}
resource "azuread_app_role_assignment" "aws_pilot" {
  count               = var.aws_federation == null ? 0 : 1
  principal_object_id = var.aws_federation.assigned_user_id
  resource_object_id  = data.azuread_service_principal.aws[0].object_id
  app_role_id         = try(local.aws_app_roles[0], "00000000-0000-0000-0000-000000000000")
  lifecycle {
    precondition {
      condition     = data.azuread_service_principal.aws[0].app_role_assignment_required && data.azuread_service_principal.aws[0].preferred_single_sign_on_mode == "saml" && length(local.aws_app_roles) == 1
      error_message = "Require SAML, assignment-only sign-in and one enabled user role matching the dedicated AWS trust."
    }
  }
}
