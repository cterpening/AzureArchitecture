variable "online_inference" {
  description = "Private AKS inference router, preprovisioned TLS secret in azureml and scoring FQDN."
  type = object({
    cluster_resource_group = string
    cluster_name           = string
    tls_secret             = string
    private_fqdn           = string
  })
  default = null
}

data "azurerm_kubernetes_cluster" "scoring" {
  count               = var.online_inference == null ? 0 : 1
  name                = var.online_inference.cluster_name
  resource_group_name = var.online_inference.cluster_resource_group
}

resource "azurerm_kubernetes_cluster_extension" "scoring" {
  count          = var.online_inference == null ? 0 : 1
  name           = "azureml-inference"
  cluster_id     = data.azurerm_kubernetes_cluster.scoring[0].id
  extension_type = "Microsoft.AzureML.Kubernetes"
  configuration_settings = {
    enableTraining               = "False"
    enableInference              = "True"
    inferenceRouterServiceType   = "loadBalancer"
    internalLoadBalancerProvider = "azure"
    allowInsecureConnections     = "False"
    sslSecret                    = var.online_inference.tls_secret
    sslCname                     = var.online_inference.private_fqdn
  }
}
