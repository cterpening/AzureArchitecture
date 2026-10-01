output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "hdinsight_cluster_id" {
  value = azurerm_hdinsight_hadoop_cluster.main.id
}