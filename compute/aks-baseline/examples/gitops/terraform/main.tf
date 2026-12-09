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

variable "cluster_id" {
  type        = string
  description = "Existing managed-identity AKS cluster resource ID."
}

variable "repository_url" {
  type        = string
  description = "Read-only HTTPS or SSH URL of the protected configuration repository."
}

variable "branch" {
  type    = string
  default = "main"
}

variable "configuration_path" {
  type    = string
  default = "./compute/aks-baseline/examples/gitops/config"
}

variable "source_secret_name" {
  type        = string
  default     = null
  description = "For private Git, pre-create this read-only Flux Git authentication secret in both delivery namespaces."
}

resource "azurerm_kubernetes_cluster_extension" "flux" {
  name           = "flux"
  cluster_id     = var.cluster_id
  extension_type = "microsoft.flux"
  release_train  = "Stable"
}

resource "azurerm_kubernetes_flux_configuration" "delivery" {
  for_each = toset(["staging", "production"])

  name                              = "delivery-${each.key}"
  namespace                         = "delivery-${each.key}"
  cluster_id                        = var.cluster_id
  scope                             = "namespace"
  continuous_reconciliation_enabled = true

  git_repository {
    url                      = var.repository_url
    reference_type           = "branch"
    reference_value          = var.branch
    local_auth_reference     = var.source_secret_name
    sync_interval_in_seconds = 60
    timeout_in_seconds       = 60
  }

  kustomizations {
    name                       = "workload"
    path                       = "${trimsuffix(var.configuration_path, "/")}/${each.key}"
    garbage_collection_enabled = true
    recreating_enabled         = false
    sync_interval_in_seconds   = 60
    retry_interval_in_seconds  = 60
    timeout_in_seconds         = 180
  }

  depends_on = [azurerm_kubernetes_cluster_extension.flux]
}
