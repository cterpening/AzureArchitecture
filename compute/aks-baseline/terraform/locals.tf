locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-aks-baseline-${var.environment}"
  log_analytics_name  = "log-aks-baseline-${var.environment}"
  identity_name       = "id-aks-baseline-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "aks-baseline"
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
}
locals {
  naming = {
    log_analytics = "${var.cluster_name}-logs"
    vnet          = "${var.cluster_name}-vnet"
    diagnostics   = "${var.cluster_name}-diagnostics"
  }

  # Subnet names
  node_pools = {
    system = {
      name = "system"
      labels = {
        "nodepool-type" = "system"
        "environment"   = var.tags["Environment"]
        "nodepoolos"    = "linux"
      }
    }
    user = {
      name   = "user"
      taints = []
      labels = {
        "nodepool-type" = "user"
        "environment"   = var.tags["Environment"]
        "nodepoolos"    = "linux"
      }
    }
  }

  # Diagnostic log categories
  subnet_names = {
    system_nodes = "system-nodes-subnet"
    user_nodes   = "user-nodes-subnet"
    pods         = "pods-subnet"
  }

  # Node pool configurations
}

locals {
  kubelet_identity = azurerm_kubernetes_cluster.aks.kubelet_identity[0]
}
