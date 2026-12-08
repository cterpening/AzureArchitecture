# Terraform diagnostic categories awaiting review

On December 8, 2026, the 267 Terraform starters contained 337 native diagnostic-setting declarations. Of those, 282 in 212 starters enable the literal category group `allLogs`, the metric category `AllMetrics`, or both. The comparison checked the exact ARM type of the target, including storage service children, against Microsoft's published indexes and the DS Export column in the metric references. It counted each source declaration once, including declarations with `count` or `for_each`. [Supported resource logs](https://learn.microsoft.com/azure/azure-monitor/reference/logs-index) and [supported metrics](https://learn.microsoft.com/azure/azure-monitor/reference/metrics-index)

The 36 declarations below need service-specific verification. The appropriate index has no entry for the requested type in 24 log cases and 22 metric cases, with 10 declarations in both groups. For every remaining `AllMetrics` target with an indexed metric page, at least one listed metric supports diagnostic-settings export. Category availability can still vary by SKU, resource kind and regional rollout. This comparison covers the two literal generic categories in native Terraform settings. Individual named categories, embedded ARM resources and Bicep require separate review.

An index omission leaves support unresolved. For example, Microsoft documents logging for Azure Communication Services even though its resource type is absent from the log index. Check the service monitoring guide and, with a representative existing resource, inspect `az monitor diagnostic-settings categories list --resource <resource-id>` before changing a setting. [Communication Services logging](https://learn.microsoft.com/azure/communication-services/concepts/analytics/enable-logging) and [diagnostic category discovery](https://learn.microsoft.com/cli/azure/monitor/diagnostic-settings/categories#az-monitor-diagnostic-settings-categories-list)

| Starter and source | Terraform diagnostic setting | Target ARM type | Category requiring verification |
|---|---|---|---|
| [compute/aks-fleet-manager](../compute/aks-fleet-manager/monitoring.tf#L23) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.ContainerService/fleets` | `AllMetrics` |
| [compute/azure-container-apps-jobs](../compute/azure-container-apps-jobs/monitoring.tf#L23) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.App/jobs` | `allLogs` |
| [compute/azure-kubernetes-fleet](../compute/azure-kubernetes-fleet/monitoring.tf#L23) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.ContainerService/fleets` | `AllMetrics` |
| [compute/azure-red-hat-openshift](../compute/azure-red-hat-openshift/monitoring.tf#L23) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.RedHatOpenShift/openShiftClusters` | `allLogs`, `AllMetrics` |
| [compute/azure-virtual-desktop](../compute/azure-virtual-desktop/monitoring.tf#L16) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.DesktopVirtualization/hostPools` | `AllMetrics` |
| [compute/azure-vmss-autoscale](../compute/azure-vmss-autoscale/monitoring.tf#L15) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.Compute/virtualMachineScaleSets` | `allLogs` |
| [compute/container-apps-dapr](../compute/container-apps-dapr/monitoring.tf#L22) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.App/containerApps` | `allLogs` |
| [compute/container-apps-jobs](../compute/container-apps-jobs/monitoring.tf#L15) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.App/jobs` | `allLogs` |
| [compute/service-fabric-managed](../compute/service-fabric-managed/monitoring.tf#L16) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.ServiceFabric/managedClusters` | `allLogs`, `AllMetrics` |
| [compute/service-fabric-stateful](../compute/service-fabric-stateful/monitoring.tf#L23) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.ServiceFabric/clusters` | `allLogs`, `AllMetrics` |
| [data/azure-databricks](../data/azure-databricks/monitoring.tf#L23) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.Databricks/workspaces` | `AllMetrics` |
| [data/azure-hdinsight](../data/azure-hdinsight/monitoring.tf#L23) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.HDInsight/clusters` | `allLogs` |
| [data/databricks-delta-lake](../data/databricks-delta-lake/monitoring.tf#L15) | `azurerm_monitor_diagnostic_setting.dbw_diag` | `Microsoft.Databricks/workspaces` | `AllMetrics` |
| [data/databricks-unity-catalog](../data/databricks-unity-catalog/monitoring.tf#L16) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.Databricks/workspaces` | `AllMetrics` |
| [devops/azure-load-testing](../devops/azure-load-testing/monitoring.tf#L15) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.LoadTestService/loadTests` | `AllMetrics` |
| [devops/azure-load-testing-new](../devops/azure-load-testing-new/monitoring.tf#L15) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.LoadTestService/loadTests` | `AllMetrics` |
| [devops/devtest-labs](../devops/devtest-labs/monitoring.tf#L23) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.DevTestLab/labs` | `allLogs`, `AllMetrics` |
| [devops/lab-services](../devops/lab-services/monitoring.tf#L16) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.LabServices/labs` | `allLogs`, `AllMetrics` |
| [hybrid/azure-stack-hci](../hybrid/azure-stack-hci/monitoring.tf#L15) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.AzureStackHCI/clusters` | `allLogs` |
| [industry/azure-maps](../industry/azure-maps/monitoring.tf#L16) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.Maps/accounts` | `allLogs` |
| [industry/azure-orbital](../industry/azure-orbital/monitoring.tf#L16) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.Orbital/spacecrafts` | `allLogs` |
| [industry/iot-central](../industry/iot-central/monitoring.tf#L16) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.IoTCentral/iotApps` | `allLogs` |
| [integration/azure-communication-services](../integration/azure-communication-services/monitoring.tf#L23) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.Communication/communicationServices` | `allLogs`, `AllMetrics` |
| [integration/communication-services](../integration/communication-services/monitoring.tf#L15) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.Communication/communicationServices` | `allLogs`, `AllMetrics` |
| [integration/notification-hubs-mobile-push](../integration/notification-hubs-mobile-push/monitoring.tf#L15) | `azurerm_monitor_diagnostic_setting.nhns_diag` | `Microsoft.NotificationHubs/namespaces` | `AllMetrics` |
| [networking/azure-virtual-network-manager](../networking/azure-virtual-network-manager/monitoring.tf#L23) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.Network/networkManagers` | `AllMetrics` |
| [networking/private-link-service](../networking/private-link-service/monitoring.tf#L16) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.Network/privateLinkServices` | `allLogs` |
| [reliability/availability-zones](../reliability/availability-zones/monitoring.tf#L15) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.Compute/virtualMachineScaleSets` | `allLogs` |
| [security/azure-attestation](../security/azure-attestation/monitoring.tf#L23) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.Attestation/attestationProviders` | `AllMetrics` |
| [security/azure-ddos-ip-protection](../security/azure-ddos-ip-protection/monitoring.tf#L23) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.Network/ddosProtectionPlans` | `allLogs`, `AllMetrics` |
| [security/azure-sentinel](../security/azure-sentinel/monitoring.tf#L23) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.SecurityInsights/onboardingStates` | `allLogs`, `AllMetrics` |
| [security/entra-external-id](../security/entra-external-id/monitoring.tf#L23) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.AzureActiveDirectory/b2cDirectories` | `allLogs`, `AllMetrics` |
| [storage/azure-elastic-san](../storage/azure-elastic-san/monitoring.tf#L23) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.ElasticSan/elasticSans` | `allLogs` |
| [storage/azure-file-sync](../storage/azure-file-sync/monitoring.tf#L15) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.StorageSync/storageSyncServices` | `allLogs` |
| [storage/azure-netapp-files](../storage/azure-netapp-files/monitoring.tf#L16) | `azurerm_monitor_diagnostic_setting.main` | `Microsoft.NetApp/netAppAccounts` | `allLogs` |
| [web/static-web-apps-cdn](../web/static-web-apps-cdn/monitoring.tf#L15) | `azurerm_monitor_diagnostic_setting.cdn_diag` | `Microsoft.Cdn/profiles/endpoints` | `AllMetrics` |

See the [verified scope changes and migration guidance](../scripts/diagnostic-setting-scopes.md) for the settings corrected during this review.
