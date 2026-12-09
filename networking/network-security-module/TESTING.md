# Network security module tests

## Local configuration

Run from this directory. The Bicep test compiles the template and checks NSG associations, CIDRs, diagnostics and web ingress controls. The Terraform suite covers optional integrations as well. The cross-language check compares all 22 rules in both public and restricted modes.

```sh
python bicep/tests/validate.py --bicep bicep
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python tests/check_rule_parity.py --terraform terraform --bicep bicep --plugin-dir <provider-mirror>
```

## Connectivity in a deployed VNet

Supply reachable test hosts, listening services and, for the Internet cases, a public frontend. The templates create the network only. Check the effective rules on both network interfaces and subnets, routes and host firewalls when the result differs from the expected decision. Use the [architecture rule matrix](ARCHITECTURE_part1.md) for source and destination ranges.

| New TCP connection | Expected decision for the starter's subnet NSGs |
| --- | --- |
| Web to app, TCP 443 | Allow |
| Web to data, TCP 1433 | Deny at data inbound |
| App to data, TCP 1433 | Allow |
| Internet to web, TCP 443 | Allow with public web enabled, deny with it disabled |
| Internet to web, TCP 3389 | Deny |
| Management RDP from the configured source | Allow when the source matches, deny otherwise |

From the source host, replace the example address and port with the destination listener.

```powershell
Test-NetConnection -ComputerName 10.0.2.10 -Port 443 -InformationLevel Detailed
```

Change the managed configuration and review the deployment diff when a rule needs adjustment. [Effective rules and troubleshooting](ARCHITECTURE_part2.md)

### Inspect individual rules

In an existing deployment, list the configured rules with `az network nsg rule list --resource-group rg-app-prod --nsg-name nsg-app-web-prod --output table`. Adjust the resource names for the target environment. With default CIDRs and public web enabled, the following rules should be present.

| Tier | Rule | Priority | Source | Destination port | Access |
| --- | --- | --- | --- | --- | --- |
| Web | AllowHTTPSInbound | 100 | Internet | 443 | Allow |
| Web | AllowHTTPInbound | 110 | Internet | 80 | Allow |
| Web | DenyRDPInbound | 500 | Internet | 3389 | Deny |
| Web | DenySSHInbound | 510 | Internet | 22 | Deny |
| Data | AllowSQLFromAppTier | 100 | 10.0.2.0/24 | 1433 | Allow |
| Data | AllowCosmosFromAppTier | 110 | 10.0.2.0/24 | 443 | Allow |
| Data | DenyAllInbound | 1000 | Any | Any | Deny |

## Diagnostics

When a workspace is configured, the NSG diagnostic settings write event and rule-counter records to `AzureDiagnostics`. Look for recent records from the deployed NSGs.

```kusto
AzureDiagnostics
| where TimeGenerated > ago(1d)
| where ResourceProvider == "MICROSOFT.NETWORK"
| where Category in ("NetworkSecurityGroupEvent", "NetworkSecurityGroupRuleCounter")
| summarize records = count() by _ResourceId, Category
```

Flow logs are a separate optional export. For an existing legacy NSG flow log with Traffic Analytics, verify the workspace and storage destination on the matching regional watcher. New deployments can use VNet flow logs. [NSG diagnostic log categories](https://learn.microsoft.com/azure/azure-monitor/reference/supported-logs/microsoft-network-networksecuritygroups-logs) · [Flow log migration](https://learn.microsoft.com/azure/network-watcher/nsg-flow-logs-overview)

For existing NSG flow logs, summarize denied inbound and outbound flows by rule and port. Traffic Analytics writes VNet flow logs to `NTANetAnalytics` with a different schema. [Traffic Analytics fields](https://learn.microsoft.com/azure/network-watcher/traffic-analytics-schema)

```kusto
AzureNetworkAnalytics_CL
| where TimeGenerated > ago(1d) and SubType_s == "FlowLog" and FlowStatus_s == "D"
| summarize inbound = sum(DeniedInFlows_d), outbound = sum(DeniedOutFlows_d)
    by NSGList_s, NSGRule_s, DestPort_d
| sort by inbound desc, outbound desc
```
