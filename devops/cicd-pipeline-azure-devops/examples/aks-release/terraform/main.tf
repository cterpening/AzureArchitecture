terraform {
  required_version = ">= 1.3"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.117"
    }
  }
}

provider "azurerm" {
  features {}
}

variable "targets" {
  description = "Classic RBAC ACR and existing AKS kubelet identity per delivery stage."
  type = map(object({
    registry_id          = string
    kubelet_principal_id = string
  }))
  validation {
    condition     = toset(keys(var.targets)) == toset(["staging", "production"]) && length(distinct([for t in var.targets : lower(t.registry_id)])) == 2
    error_message = "Provide distinct staging and production registry resource IDs."
  }
}

resource "azurerm_role_assignment" "kubelet_pull" {
  for_each                         = var.targets
  scope                            = each.value.registry_id
  role_definition_name             = "AcrPull"
  principal_id                     = each.value.kubelet_principal_id
  skip_service_principal_aad_check = true
}
