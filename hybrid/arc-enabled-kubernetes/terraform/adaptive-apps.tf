variable "adaptive_delivery" {
  description = "Reconcile reviewed Radius environment and app manifests from a public HTTPS Git repository commit."
  type = object({
    repository = string
    commit     = string
    path       = string
    namespace  = string
  })
  default = null
  validation {
    condition = var.adaptive_delivery == null ? true : (
      can(regex("^https://[^ @]+$", var.adaptive_delivery.repository)) &&
      can(regex("^[a-f0-9]{40}$", var.adaptive_delivery.commit)) &&
      startswith(var.adaptive_delivery.path, "./") && !strcontains(var.adaptive_delivery.path, "..") &&
      can(regex("^[a-z0-9]([-a-z0-9]*[a-z0-9])?$", var.adaptive_delivery.namespace))
    )
    error_message = "Use a public HTTPS repository, a full commit hash, a relative release path and a Kubernetes namespace."
  }
}

resource "azurerm_kubernetes_flux_configuration" "adaptive" {
  count      = var.adaptive_delivery == null ? 0 : 1
  name       = "adaptive-dispatch"
  cluster_id = azurerm_arc_kubernetes_cluster.main.id
  namespace  = var.adaptive_delivery.namespace
  scope      = "namespace"

  git_repository {
    url                      = var.adaptive_delivery.repository
    reference_type           = "commit"
    reference_value          = var.adaptive_delivery.commit
    sync_interval_in_seconds = 60
  }

  kustomizations {
    name                       = "platform"
    path                       = "${var.adaptive_delivery.path}/platform"
    garbage_collection_enabled = false
  }
  kustomizations {
    name                       = "application"
    path                       = "${var.adaptive_delivery.path}/application"
    depends_on                 = ["platform"]
    garbage_collection_enabled = false
  }
  depends_on = [azurerm_arc_kubernetes_cluster_extension.flux]
}
