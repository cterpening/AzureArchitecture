terraform {
  required_version = ">= 1.11"
  required_providers {
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3.10.0"
    }
  }
}
provider "azuread" {}

variable "pilot_group_id" {
  type = string
  validation {
    condition     = can(regex("(?i)^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", var.pilot_group_id))
    error_message = "Supply the pilot security group's object ID."
  }
}
variable "emergency_group_id" {
  type = string
  validation {
    condition     = can(regex("(?i)^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", var.emergency_group_id)) && lower(var.emergency_group_id) != lower(var.pilot_group_id)
    error_message = "Supply a distinct emergency access group object ID."
  }
}
variable "enforce" {
  type    = bool
  default = false
}

locals {
  exchange_online = "00000002-0000-0ff1-ce00-000000000000"
  profiles        = jsondecode(file("${path.module}/profiles.json"))
}

resource "azuread_conditional_access_policy" "exchange" {
  for_each     = local.profiles
  display_name = "Exchange pilot - ${each.value.name}"
  state        = var.enforce ? "enabled" : "enabledForReportingButNotEnforced"

  conditions {
    client_app_types = each.value.clients
    applications {
      included_applications = [local.exchange_online]
    }
    users {
      included_groups = [var.pilot_group_id]
      excluded_groups = [var.emergency_group_id]
    }
    dynamic "platforms" {
      for_each = length(each.value.platforms) > 0 ? [each.value.platforms] : []
      content {
        included_platforms = platforms.value
      }
    }
  }
  grant_controls {
    operator          = "AND"
    built_in_controls = each.value.controls
  }
}

output "policy_ids" {
  value = { for key, policy in azuread_conditional_access_policy.exchange : key => policy.object_id }
}
