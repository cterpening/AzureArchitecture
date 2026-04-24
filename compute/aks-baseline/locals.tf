# Local values for AKS Baseline
locals {
  # Naming conventions
  naming = {
    log_analytics = "${var.cluster_name}-logs"
    vnet          = "${var.cluster_name}-vnet"
    diagnostics   = "${var.cluster_name}-diagnostics"
  }

  # Subnet names
  subnet_names = {
    system_nodes = "system-nodes-subnet"
    user_nodes   = "user-nodes-subnet"
    pods         = "pods-subnet"
  }

  # Node pool configurations
  node_pools = {
    system = {
      name   = "system"
      taints = ["CriticalAddonsOnly=true:NoSchedule"]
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
  diagnostic_logs = [
    "kube-apiserver",
    "kube-controller-manager",
    "kube-scheduler",
    "kube-audit",
    "cluster-autoscaler"
  ]
}