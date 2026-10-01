# ---------------------------------------------------------------------------
# Arc-enabled Kubernetes clusters
#
# Each cluster must first be connected via the Arc agent:
#   az connectedk8s connect --name <name> --resource-group <rg>
#
# Then import into Terraform state:
#   terraform import \
#     'azurerm_arc_kubernetes_cluster.clusters["<name>"]' \
#     /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.Kubernetes/connectedClusters/<name>
# ---------------------------------------------------------------------------

resource "azurerm_arc_kubernetes_cluster" "clusters" {
  for_each = local.arc_k8s_map

  name                         = each.value.name
  resource_group_name          = azurerm_resource_group.main.name
  location                     = coalesce(each.value.location, local.location)
  agent_public_key_certificate = "Cg==" # placeholder; actual cert is set by az connectedk8s connect and ignored via lifecycle

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags

  lifecycle {
    # agent_public_key_certificate is managed by the Arc agent bootstrap process
    ignore_changes = [agent_public_key_certificate]
  }
}

# ---------------------------------------------------------------------------
# Container Insights extension
# ---------------------------------------------------------------------------

resource "azurerm_arc_kubernetes_cluster_extension" "container_insights" {
  for_each = var.enable_container_insights ? local.arc_k8s_map : {}

  name           = "azuremonitor-containers"
  cluster_id     = azurerm_arc_kubernetes_cluster.clusters[each.key].id
  extension_type = "Microsoft.AzureMonitor.Containers"

  identity {
    type = "SystemAssigned"
  }

  configuration_settings = {
    "logAnalyticsWorkspaceResourceID" = try(azurerm_log_analytics_workspace.main[0].id, null)
    "omsagent.secret.wsid"            = try(azurerm_log_analytics_workspace.main[0].workspace_id, null)
  }

  depends_on = [azurerm_arc_kubernetes_cluster.clusters]
}

# ---------------------------------------------------------------------------
# GitOps (Flux v2) configuration
# ---------------------------------------------------------------------------

resource "azurerm_arc_kubernetes_flux_configuration" "gitops" {
  for_each = (var.enable_gitops && var.gitops_repo_url != "") ? local.arc_k8s_map : {}

  name       = "gitops-${each.value.name}"
  cluster_id = azurerm_arc_kubernetes_cluster.clusters[each.key].id
  namespace  = "flux-system"
  scope      = "cluster"

  git_repository {
    url                      = var.gitops_repo_url
    reference_type           = "branch"
    reference_value          = var.gitops_repo_branch
    sync_interval_in_seconds = 60
    timeout_in_seconds       = 300
  }

  kustomizations {
    name                       = "apps"
    path                       = var.gitops_repo_path
    sync_interval_in_seconds   = 60
    retry_interval_in_seconds  = 30
    garbage_collection_enabled = true
  }

  depends_on = [azurerm_arc_kubernetes_cluster_extension.container_insights]
}
