#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Generates monitoring.tf and adds enable_monitoring variable for patterns that lack it.
    Each entry maps: pattern path => primary resource type label + resource name in TF
#>

param([switch]$DryRun)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Map of pattern => [tf_resource_type, tf_resource_name, diag_target_expression]
$patterns = [ordered]@{
  "ai-ml/ai-search-semantic"            = @("azurerm_search_service",                "main",  "azurerm_search_service.main.id",                    "AI Search")
  "ai-ml/azure-bot-service"             = @("azurerm_bot_service_azure_bot",          "main",  "azurerm_bot_service_azure_bot.main.id",              "Bot Service")
  "ai-ml/cognitive-services"            = @("azurerm_cognitive_account",              "main",  "azurerm_cognitive_account.main.id",                  "Cognitive Services")
  "ai-ml/openai-batch"                  = @("azurerm_cognitive_account",              "openai","azurerm_cognitive_account.openai.id",                "OpenAI")
  "compute/azure-virtual-desktop"       = @("azurerm_virtual_desktop_host_pool",      "main",  "azurerm_virtual_desktop_host_pool.main.id",           "AVD Host Pool")
  "compute/container-apps-microservices"= @("azurerm_container_app_environment",      "main",  "azurerm_container_app_environment.main.id",           "Container Apps")
  "compute/functions-durable"           = @("azurerm_linux_function_app",             "main",  "azurerm_linux_function_app.main.id",                  "Functions Durable")
  "compute/functions-flex-consumption"  = @("azurerm_linux_function_app",             "main",  "azurerm_linux_function_app.main.id",                  "Functions Flex")
  "compute/service-fabric-managed"      = @("azurerm_service_fabric_managed_cluster", "main",  "azurerm_service_fabric_managed_cluster.main.id",      "Service Fabric")
  "data/cosmos-db-multi-region"         = @("azurerm_cosmosdb_account",               "main",  "azurerm_cosmosdb_account.main.id",                    "Cosmos DB Multi-Region")
  "data/cosmos-db-serverless"           = @("azurerm_cosmosdb_account",               "main",  "azurerm_cosmosdb_account.main.id",                    "Cosmos DB Serverless")
  "data/databricks-unity-catalog"       = @("azurerm_databricks_workspace",           "main",  "azurerm_databricks_workspace.main.id",                "Databricks")
  "data/event-hubs-capture"             = @("azurerm_eventhub_namespace",             "main",  "azurerm_eventhub_namespace.main.id",                  "Event Hubs")
  "data/synapse-analytics-end-to-end"   = @("azurerm_synapse_workspace",              "main",  "azurerm_synapse_workspace.main.id",                   "Synapse")
  "database/mariadb"                    = @("azurerm_mariadb_server",                 "main",  "azurerm_mariadb_server.main.id",                      "MariaDB")
  "database/sql-ledger"                 = @("azurerm_mssql_server",                   "main",  "azurerm_mssql_server.main.id",                        "SQL Ledger")
  "devops/acr-premium"                  = @("azurerm_container_registry",             "main",  "azurerm_container_registry.main.id",                  "Container Registry")
  "devops/azure-dev-box"                = @("azurerm_dev_center",                     "main",  "azurerm_dev_center.main.id",                          "Dev Box")
  "devops/chaos-studio"                 = @("azurerm_chaos_studio_target",            "main",  "azurerm_resource_group.main.id",                      "Chaos Studio")
  "devops/deployment-environments"      = @("azurerm_dev_center",                     "main",  "azurerm_dev_center.main.id",                          "Deployment Environments")
  "devops/image-builder"                = @("azurerm_shared_image_gallery",           "main",  "azurerm_shared_image_gallery.main.id",                "Image Builder")
  "devops/lab-services"                 = @("azurerm_lab_service_lab",                "main",  "azurerm_resource_group.main.id",                      "Lab Services")
  "disaster-recovery/site-recovery"     = @("azurerm_recovery_services_vault",        "main",  "azurerm_recovery_services_vault.main.id",             "Site Recovery")
  "hybrid/arc-kubernetes"               = @("azurerm_arc_kubernetes_cluster",         "main",  "azurerm_resource_group.main.id",                      "Arc Kubernetes")
  "hybrid/arc-sql-server"               = @("azurerm_arc_machine",                    "main",  "azurerm_resource_group.main.id",                      "Arc SQL Server")
  "hybrid/azure-migrate"                = @("azurerm_storage_account",                "main",  "azurerm_storage_account.main.id",                     "Azure Migrate")
  "industry/azure-maps"                 = @("azurerm_maps_account",                   "main",  "azurerm_maps_account.main.id",                        "Azure Maps")
  "industry/azure-orbital"              = @("azurerm_orbital_spacecraft",             "main",  "azurerm_resource_group.main.id",                      "Azure Orbital")
  "industry/iot-central"                = @("azurerm_iotcentral_application",         "main",  "azurerm_iotcentral_application.main.id",              "IoT Central")
  "industry/iot-hub-dps"                = @("azurerm_iothub",                         "main",  "azurerm_iothub.main.id",                              "IoT Hub DPS")
  "integration/apim-consumption"        = @("azurerm_api_management",                 "main",  "azurerm_api_management.main.id",                      "APIM Consumption")
  "integration/apim-developer-portal"   = @("azurerm_api_management",                 "main",  "azurerm_api_management.main.id",                      "APIM Developer Portal")
  "integration/logic-apps-standard"     = @("azurerm_logic_app_standard",             "main",  "azurerm_logic_app_standard.main.id",                  "Logic Apps Standard")
  "integration/service-bus-dlq"         = @("azurerm_servicebus_namespace",           "main",  "azurerm_servicebus_namespace.main.id",                "Service Bus DLQ")
  "networking/agic-aks"                 = @("azurerm_kubernetes_cluster",             "main",  "azurerm_kubernetes_cluster.main.id",                  "AGIC AKS")
  "networking/azure-bastion"            = @("azurerm_bastion_host",                   "main",  "azurerm_bastion_host.main.id",                        "Azure Bastion")
  "networking/firewall-premium"         = @("azurerm_firewall",                       "main",  "azurerm_firewall.main.id",                            "Firewall Premium")
  "networking/hub-spoke-topology"       = @("azurerm_firewall",                       "main",  "azurerm_firewall.main.id",                            "Hub-Spoke")
  "networking/network-watcher"          = @("azurerm_network_watcher",                "main",  "azurerm_network_watcher.main.id",                     "Network Watcher")
  "networking/private-dns-zones"        = @("azurerm_private_dns_zone",               "main",  "azurerm_resource_group.main.id",                      "Private DNS Zones")
  "networking/private-link-service"     = @("azurerm_private_link_service",           "main",  "azurerm_private_link_service.main.id",                "Private Link Service")
  "networking/traffic-manager"          = @("azurerm_traffic_manager_profile",        "main",  "azurerm_traffic_manager_profile.main.id",             "Traffic Manager")
  "reliability/mission-critical-baseline"=@("azurerm_cdn_frontdoor_profile",          "main",  "azurerm_cdn_frontdoor_profile.main.id",               "Mission Critical Baseline")
  "security/defender-for-iot"           = @("azurerm_iothub",                         "main",  "azurerm_iothub.main.id",                              "Defender for IoT")
  "security/managed-identity-federation"= @("azurerm_user_assigned_identity",         "main",  "azurerm_resource_group.main.id",                      "Managed Identity Federation")
  "storage/azure-netapp-files"          = @("azurerm_netapp_account",                 "main",  "azurerm_resource_group.main.id",                      "NetApp Files")
  "storage/storage-lifecycle-mgmt"      = @("azurerm_storage_account",                "main",  "azurerm_storage_account.main.id",                     "Storage Lifecycle")
  "web/app-service-autoscale"           = @("azurerm_service_plan",                   "main",  "azurerm_service_plan.main.id",                        "App Service Autoscale")
  "web/azure-web-pubsub"                = @("azurerm_web_pubsub",                     "main",  "azurerm_web_pubsub.main.id",                          "Web PubSub")
  "web/static-web-apps-hybrid"          = @("azurerm_static_web_app",                 "main",  "azurerm_static_web_app.main.id",                      "Static Web Apps Hybrid")
}

$enableMonVar = @'

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days."
  type        = number
  default     = 30
}
'@

$created = 0; $skipped = 0

foreach ($kvp in $patterns.GetEnumerator()) {
    $pattern   = $kvp.Key
    $info      = $kvp.Value
    $diagTarget= $info[2]
    $label     = $info[3]
    $slug      = Split-Path $pattern -Leaf

    $monFile = "$($pattern -replace '/','\')\\monitoring.tf"
    $varFile = "$($pattern -replace '/','\')\\variables.tf"

    if (-not (Test-Path $varFile)) { Write-Host "SKIP (no variables.tf): $pattern"; $skipped++; continue }
    if (Test-Path $monFile) { Write-Host "SKIP (monitoring.tf exists): $pattern"; $skipped++; continue }

    # Detect tag variable name: local.tags or local.common_tags or var.tags
    $mainContent = Get-ChildItem ($pattern -replace '/','\') -Filter "*.tf" -EA SilentlyContinue |
                   Where-Object { $_.FullName -notlike "*\.terraform*" } |
                   ForEach-Object { Get-Content $_.FullName -Raw } | Out-String
    $tagRef = if ($mainContent -match 'local\.common_tags') { "local.common_tags" }
              elseif ($mainContent -match 'local\.tags')    { "local.tags" }
              else                                          { "var.tags" }
    $namePrefix = if ($mainContent -match 'var\.environment') { "`${var.environment}" } else { "prod" }

    $monContent = @"
# ---------------------------------------------------------------------------
# Optional CAF monitoring — controlled by var.enable_monitoring (default: true)
# Set enable_monitoring = false to deploy without Log Analytics / diagnostics.
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  count = var.enable_monitoring ? 1 : 0

  name                = "log-${slug}-${namePrefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = $tagRef
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  count = var.enable_monitoring ? 1 : 0

  name                       = "diag-${slug}-${namePrefix}"
  target_resource_id         = $diagTarget
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
"@

    if (-not $DryRun) {
        Set-Content -Path $monFile -Value $monContent -NoNewline

        # Add variables if missing
        $varContent = Get-Content $varFile -Raw
        if ($varContent -notmatch 'variable\s+"enable_monitoring"') {
            Add-Content -Path $varFile -Value $enableMonVar
        }
    }
    Write-Host "[+] $pattern"
    $created++
}

Write-Host "`nDone. Created: $created  Skipped: $skipped"
