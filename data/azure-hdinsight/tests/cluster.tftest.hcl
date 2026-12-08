mock_provider "azurerm" {}

variables {
  gateway_password = "Mock-Gateway-Only-92!"
  node_password    = "Mock-Node-Only-23!"
}

run "hadoop_cluster_defaults" {
  command = plan
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 1 &&
      azurerm_hdinsight_hadoop_cluster.main.cluster_version == "5.1" &&
      azurerm_hdinsight_hadoop_cluster.main.component_version[0].hadoop == "3.3" &&
      azurerm_hdinsight_hadoop_cluster.main.roles[0].head_node[0].vm_size == "Standard_E4a_V4" &&
      azurerm_hdinsight_hadoop_cluster.main.roles[0].worker_node[0].vm_size == "Standard_E4a_V4" &&
      azurerm_hdinsight_hadoop_cluster.main.gateway[0].password == var.gateway_password &&
      azurerm_hdinsight_hadoop_cluster.main.roles[0].worker_node[0].password == var.node_password
    )
    error_message = "Provision supported Hadoop and HDInsight versions with separately supplied gateway and SSH credentials."
  }
}

run "regional_sizes_without_monitoring" {
  command = plan
  variables {
    enable_monitoring   = false
    head_node_vm_size   = "Standard_E8a_V4"
    worker_node_vm_size = "Standard_E16a_V4"
  }
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 &&
      azurerm_hdinsight_hadoop_cluster.main.roles[0].head_node[0].vm_size == var.head_node_vm_size &&
      azurerm_hdinsight_hadoop_cluster.main.roles[0].worker_node[0].vm_size == var.worker_node_vm_size
    )
    error_message = "Use the selected regional VM sizes with monitoring disabled."
  }
}
