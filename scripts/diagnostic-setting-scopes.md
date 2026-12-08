# Terraform diagnostic settings by resource scope

These starters send diagnostic data to an existing Log Analytics workspace in the configuration. Review the Terraform plan when upgrading a deployment that already has diagnostic settings in state. The monitoring switch controls the corresponding settings.

## Azure Storage

The original account-level setting keeps its Terraform address and workspace destination and exports the `Transaction` metric category. Separate settings on storage service endpoints collect `StorageRead`, `StorageWrite` and `StorageDelete`. Enabling the service settings can increase log ingestion and charges. [Microsoft's storage diagnostic settings example](https://learn.microsoft.com/azure/azure-monitor/platform/resource-manager-diagnostic-settings)

| Starters | Service endpoints with new log settings |
|---|---|
| `ai-ml/azure-ai-foundry`, `compute/azure-cyclecloud`, `data/microsoft-fabric-analytics`, `storage/azure-backup-blobs`, `storage/storage-lifecycle-mgmt`, `web/cdn-blob-static-site` | Blob service |
| `hpc/cyclecloud-slurm` | File service for the premium FileStorage account |
| `storage/azure-storage-account-secure` | Blob, file, queue and table services on the general-purpose account |

## Platform metrics and diagnostic export

Azure Monitor publishes platform metrics independently of diagnostic settings. Every metric in the following resource-type references has **DS Export** set to **No**. The starter settings retain resource logs and omit the ineffective `AllMetrics` export.

- [Cosmos DB accounts](https://learn.microsoft.com/azure/azure-monitor/reference/supported-metrics/microsoft-documentdb-databaseaccounts-metrics)
- [Managed Grafana](https://learn.microsoft.com/azure/azure-monitor/reference/supported-metrics/microsoft-dashboard-grafana-metrics)
- [Backup vaults](https://learn.microsoft.com/azure/azure-monitor/reference/supported-metrics/microsoft-dataprotection-backupvaults-metrics) and [Recovery Services vaults](https://learn.microsoft.com/azure/azure-monitor/reference/supported-metrics/microsoft-recoveryservices-vaults-metrics)
- [Synapse workspaces](https://learn.microsoft.com/azure/azure-monitor/reference/supported-metrics/microsoft-synapse-workspaces-metrics)
- [Static Web Apps](https://learn.microsoft.com/azure/azure-monitor/reference/supported-metrics/microsoft-web-staticsites-metrics). The settings request [the two static-site log categories](https://learn.microsoft.com/azure/azure-monitor/reference/supported-logs/microsoft-web-staticsites-logs).

In `data/synapse-analytics-end-to-end`, two settings previously targeted the same workspace and destination with overlapping categories. Terraform removes `azurerm_monitor_diagnostic_setting.main[0]` and configures all eight documented resource-log categories on `azurerm_monitor_diagnostic_setting.synapse[0]`. [Synapse resource logs](https://learn.microsoft.com/azure/azure-monitor/reference/supported-logs/microsoft-synapse-workspaces-logs)

## Network and governance scopes

In `networking/virtual-wan`, the existing `azurerm_monitor_diagnostic_setting.hub[0]` address now targets the deployed VPN gateway. A change in target ID can replace the setting. The gateway sends its four resource-log categories and exportable metrics to the same workspace. [Virtual WAN monitoring](https://learn.microsoft.com/azure/virtual-wan/monitor-virtual-wan) and [VPN gateway resource logs](https://learn.microsoft.com/azure/azure-monitor/reference/supported-logs/microsoft-network-vpngateways-logs)

For the following starters, an upgrade plans removal of the legacy `azurerm_monitor_diagnostic_setting.main[0]` if Terraform already manages it. The workspace stays under the starter's existing monitoring switch.

| Starter | Available telemetry |
|---|---|
| `networking/azure-private-dns-resolver`, `networking/dns-private-resolver` | DNS query logging requires a [DNS resolver policy](https://learn.microsoft.com/azure/dns/dns-security-policy). [Private Resolver metrics](https://learn.microsoft.com/azure/azure-monitor/reference/supported-metrics/microsoft-network-dnsresolvers-metrics) have no diagnostic-settings export. |
| `networking/azure-route-server` | Route Server exposes BGP routing and peer metrics in Azure Monitor. [Route Server monitoring](https://learn.microsoft.com/azure/route-server/monitor-route-server) and [virtual hub metric export](https://learn.microsoft.com/azure/azure-monitor/reference/supported-metrics/microsoft-network-virtualhubs-metrics) |
| `networking/nat-gateway-secure-egress` | The starter uses the Standard SKU. NAT flow logs require StandardV2 and [NAT platform metrics](https://learn.microsoft.com/azure/azure-monitor/reference/supported-metrics/microsoft-network-natgateways-metrics) have no diagnostic-settings export. [NAT gateway flow logs](https://learn.microsoft.com/azure/nat-gateway/nat-gateway-flow-logs) |
| `networking/virtual-wan-hub-spoke` | This starter deploys a WAN, hub and connections. Virtual WAN resource logging applies to a deployed gateway or firewall. [Virtual WAN monitoring](https://learn.microsoft.com/azure/virtual-wan/monitor-virtual-wan) |
| `governance/azure-policy-initiatives`, `governance/azure-lighthouse` | Review policy operations and delegated provider activity in the subscription activity log. [Activity log event schema](https://learn.microsoft.com/azure/azure-monitor/platform/activity-log-schema) and [Azure Lighthouse activity](https://learn.microsoft.com/azure/lighthouse/how-to/view-service-provider-activity) |
| `security/managed-identity-federation` | Microsoft Entra records managed identity sign-ins at the tenant scope. [Managed identity sign-ins](https://learn.microsoft.com/entra/identity/monitoring-health/concept-managed-identity-sign-ins) |

## Retention

Microsoft disabled diagnostic-settings storage retention on September 30, 2025. Six Log Analytics configurations previously set that retired field. Their workspace retention remains configured through `retention_in_days`. [Microsoft's retention migration guide](https://learn.microsoft.com/azure/azure-monitor/platform/migrate-to-azure-storage-lifecycle-policy)
