variable "location" {
  description = "Azure location of the existing Arc-enabled cluster and custom location."
  type        = string
}

variable "custom_location_id" {
  description = "Full ARM resource ID of the existing custom location enabled for the Arc data services extension."
  type        = string
  validation {
    condition     = can(regex("(?i)^/subscriptions/[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}/resourceGroups/[^/]+/providers/Microsoft[.]ExtendedLocation/customLocations/[^/]+$", var.custom_location_id))
    error_message = "Supply the full Microsoft.ExtendedLocation/customLocations ARM ID."
  }
}

variable "controller_profile" {
  description = "Contents of control.json from az arcdata dc config init for the cluster and storage classes."
  type        = any
  validation {
    condition = try(
      var.controller_profile.kind == "DataController" &&
      can(regex("^arcdata[.]microsoft[.]com/v[0-9]+$", var.controller_profile.apiVersion)) &&
      contains(["azure", "aws", "gcp", "alibaba", "onpremises", "other"], var.controller_profile.spec.infrastructure) &&
      var.controller_profile.spec.credentials.serviceAccount == "sa-arc-controller" &&
      alltrue([for volume in [var.controller_profile.spec.storage.data, var.controller_profile.spec.storage.logs] :
        length(trimspace(volume.className)) > 0 && length(trimspace(volume.size)) > 0 && length(trimspace(volume.accessMode)) > 0
      ]) &&
      length(var.controller_profile.spec.services) > 0 &&
      can(keys(var.controller_profile.spec.security)) &&
      can(keys(var.controller_profile.spec.settings.controller)) &&
      can(keys(var.controller_profile.spec.settings.azure)) &&
    try(var.controller_profile.spec.settings.azure.connectionMode, "direct") == "direct", false)
    error_message = "Use a direct-mode Kubernetes DataController control.json with an API version, infrastructure, credentials, storage classes, services, security and settings."
  }
}

variable "controller_image" {
  description = "Docker configuration matched to the installed microsoft.arcdataservices extension."
  type = object({
    registry        = string
    repository      = string
    imageTag        = string
    imagePullPolicy = string
  })
  validation {
    condition = (
      length(trimspace(var.controller_image.registry)) > 0 &&
      length(trimspace(var.controller_image.repository)) > 0 &&
      length(trimspace(var.controller_image.imageTag)) > 0 &&
      lower(var.controller_image.imageTag) != "latest" &&
      contains(["Always", "IfNotPresent", "Never"], var.controller_image.imagePullPolicy)
    )
    error_message = "Use a registry, repository, extension-matched image tag and Kubernetes image pull policy."
  }
}

variable "environment" {
  description = "Deployment environment."
  type        = string
  default     = "dev"
}

variable "owner" {
  type    = string
  default = "platform-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-000"
}

variable "enable_monitoring" {
  description = "Create a workspace and enable automatic controller log and metric upload."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days."
  type        = number
  default     = 30
  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730 && floor(var.log_retention_days) == var.log_retention_days
    error_message = "Supply a whole number between 30 and 730 days."
  }
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "workload" {
  type    = string
  default = "arc-data"
}
