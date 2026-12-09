# Secure Hybrid Network - Examples

This directory contains example configurations and scripts for the Secure Hybrid Network architecture.

## Contents

- **firewall-rules.json**: Example Azure Firewall rule configurations
- **nsg-rules.json**: Example Network Security Group rules
- **vpn-config-template.txt**: VPN device configuration template
- **monitoring-queries.kql**: Log Analytics queries for monitoring

## Firewall Rules Examples

### Application Rules

Allow outbound HTTPS to specific domains:

```bash
az network firewall application-rule create \
  --collection-name AllowWeb \
  --firewall-name afw-secure-hybrid-prod \
  --name AllowHTTPS \
  --protocols Https=443 \
  --resource-group rg-secure-hybrid-prod \
  --target-fqdns "*.microsoft.com" "*.azure.com" "*.windows.net" \
  --source-addresses "10.0.2.0/24" \
  --priority 100 \
  --action Allow
```

### Network Rules

Allow specific ports between subnets:

```bash
az network firewall network-rule create \
  --collection-name AllowInternal \
  --firewall-name afw-secure-hybrid-prod \
  --name AllowSQL \
  --protocols TCP \
  --resource-group rg-secure-hybrid-prod \
  --destination-addresses "10.0.2.0/24" \
  --destination-ports 1433 \
  --source-addresses "10.0.1.0/24" \
  --priority 200 \
  --action Allow
```

### NAT Rules

Configure DNAT for inbound traffic:

```bash
az network firewall nat-rule create \
  --collection-name InboundNAT \
  --firewall-name afw-secure-hybrid-prod \
  --name AllowRDP \
  --protocols TCP \
  --resource-group rg-secure-hybrid-prod \
  --destination-addresses <firewall-public-ip> \
  --destination-ports 3389 \
  --translated-address 10.0.2.10 \
  --translated-port 3389 \
  --source-addresses "203.0.113.0/24" \
  --priority 300 \
  --action Dnat
```

## NSG Rules Examples

### DMZ Subnet NSG

```bash
# Allow inbound from VPN Gateway
az network nsg rule create \
  --resource-group rg-secure-hybrid-prod \
  --nsg-name nsg-secure-hybrid-dmz-prod \
  --name AllowVPNInbound \
  --priority 100 \
  --source-address-prefixes "10.0.0.0/27" \
  --destination-address-prefixes "10.0.1.0/24" \
  --destination-port-ranges "*" \
  --direction Inbound \
  --access Allow \
  --protocol "*"

# Allow outbound to internal subnet
az network nsg rule create \
  --resource-group rg-secure-hybrid-prod \
  --nsg-name nsg-secure-hybrid-dmz-prod \
  --name AllowInternalOutbound \
  --priority 100 \
  --source-address-prefixes "10.0.1.0/24" \
  --destination-address-prefixes "10.0.2.0/24" \
  --destination-port-ranges "*" \
  --direction Outbound \
  --access Allow \
  --protocol "*"
```

### Internal Subnet NSG

```bash
# Allow inbound from DMZ
az network nsg rule create \
  --resource-group rg-secure-hybrid-prod \
  --nsg-name nsg-secure-hybrid-internal-prod \
  --name AllowDMZInbound \
  --priority 100 \
  --source-address-prefixes "10.0.1.0/24" \
  --destination-address-prefixes "10.0.2.0/24" \
  --destination-port-ranges "*" \
  --direction Inbound \
  --access Allow \
  --protocol "*"

# Deny all other inbound
az network nsg rule create \
  --resource-group rg-secure-hybrid-prod \
  --nsg-name nsg-secure-hybrid-internal-prod \
  --name DenyAllInbound \
  --priority 4096 \
  --source-address-prefixes "*" \
  --destination-address-prefixes "*" \
  --destination-port-ranges "*" \
  --direction Inbound \
  --access Deny \
  --protocol "*"
```

## VPN Configuration

### Test VPN Connection

```bash
# Check connection status
az network vpn-connection show \
  --name vpncon-secure-hybrid-prod \
  --resource-group rg-secure-hybrid-prod \
  --query connectionStatus

# View connection statistics
az network vpn-connection show \
  --name vpncon-secure-hybrid-prod \
  --resource-group rg-secure-hybrid-prod \
  --query "{Status:connectionStatus, IngressBytes:ingressBytesTransferred, EgressBytes:egressBytesTransferred}"
```

### Reset VPN Connection

```bash
az network vpn-connection reset \
  --name vpncon-secure-hybrid-prod \
  --resource-group rg-secure-hybrid-prod
```

### Download VPN Device Configuration

```bash
az network vpn-connection show-device-config-script \
  --name vpncon-secure-hybrid-prod \
  --resource-group rg-secure-hybrid-prod \
  --vendor "Cisco" \
  --device-family "ISR" \
  --firmware-version "IOS 15.x"
```

## Monitoring Queries

### VPN Connection Health

```kql
AzureDiagnostics
| where Category == "TunnelDiagnosticLog"
| where TimeGenerated > ago(1h)
| project TimeGenerated, status_s, remoteIP_s, message_s
| order by TimeGenerated desc
```

### Firewall Denied Traffic

```kql
AzureDiagnostics
| where Category == "AzureFirewallApplicationRule" or Category == "AzureFirewallNetworkRule"
| where msg_s contains "Deny"
| project TimeGenerated, msg_s, Protocol, SourceIP, DestinationIP, DestinationPort
| order by TimeGenerated desc
| take 100
```

### Top Talkers

```kql
AzureDiagnostics
| where Category == "AzureFirewallApplicationRule"
| summarize Count=count() by SourceIP
| order by Count desc
| take 10
```

### NSG Flow Logs Analysis

```kql
AzureNetworkAnalytics_CL
| where SubType_s == "FlowLog"
| where TimeGenerated > ago(1h)
| summarize TotalFlows=sum(AllowedInFlows_d + DeniedInFlows_d + AllowedOutFlows_d + DeniedOutFlows_d) by NSGList_s
| order by TotalFlows desc
```

## Route Table Configuration

### DMZ Route Table

```bash
# Route to internal subnet via firewall
az network route-table route create \
  --resource-group rg-secure-hybrid-prod \
  --route-table-name rt-secure-hybrid-dmz-prod \
  --name ToInternal \
  --address-prefix 10.0.2.0/24 \
  --next-hop-type VirtualAppliance \
  --next-hop-ip-address <firewall-private-ip>

# Default route to internet via firewall
az network route-table route create \
  --resource-group rg-secure-hybrid-prod \
  --route-table-name rt-secure-hybrid-dmz-prod \
  --name ToInternet \
  --address-prefix 0.0.0.0/0 \
  --next-hop-type VirtualAppliance \
  --next-hop-ip-address <firewall-private-ip>
```

### Internal Route Table

```bash
# Route to DMZ via firewall
az network route-table route create \
  --resource-group rg-secure-hybrid-prod \
  --route-table-name rt-secure-hybrid-internal-prod \
  --name ToDMZ \
  --address-prefix 10.0.1.0/24 \
  --next-hop-type VirtualAppliance \
  --next-hop-ip-address <firewall-private-ip>

# Route to on-premises via firewall
az network route-table route create \
  --resource-group rg-secure-hybrid-prod \
  --route-table-name rt-secure-hybrid-internal-prod \
  --name ToOnPrem \
  --address-prefix 192.168.0.0/16 \
  --next-hop-type VirtualAppliance \
  --next-hop-ip-address <firewall-private-ip>
```

## Testing Connectivity

### From Azure to On-Premises

```bash
# Deploy a test VM in internal subnet
az vm create \
  --resource-group rg-secure-hybrid-prod \
  --name vm-test \
  --image Canonical:ubuntu-24_04-lts:server:latest \
  --subnet <internal-subnet-id> \
  --admin-username azureuser \
  --generate-ssh-keys

# Test connectivity using Network Watcher
az network watcher test-connectivity \
  --source-resource vm-test \
  --dest-address 192.168.1.10 \
  --dest-port 443 \
  --resource-group rg-secure-hybrid-prod
```

### From On-Premises to Azure

From your on-premises network, test connectivity to Azure resources:

```bash
# Ping Azure internal subnet
ping 10.0.2.10

# Test specific port
nc -zv 10.0.2.10 443
```

## Alerts Configuration

### VPN Connection Down

```bash
az monitor metrics alert create \
  --name VPNConnectionDown \
  --resource-group rg-secure-hybrid-prod \
  --scopes <vpn-connection-id> \
  --condition "avg TunnelAverageBandwidth < 1" \
  --window-size 5m \
  --evaluation-frequency 1m \
  --action <action-group-id>
```

### Firewall High CPU

```bash
az monitor metrics alert create \
  --name FirewallHighCPU \
  --resource-group rg-secure-hybrid-prod \
  --scopes <firewall-id> \
  --condition "avg FirewallHealth > 90" \
  --window-size 5m \
  --evaluation-frequency 1m \
  --action <action-group-id>
```

## Disaster Recovery

### Backup Configuration

```bash
# Export VPN connection configuration
az network vpn-connection show \
  --name vpncon-secure-hybrid-prod \
  --resource-group rg-secure-hybrid-prod > vpn-connection-backup.json

# Export firewall rules
az network firewall show \
  --name afw-secure-hybrid-prod \
  --resource-group rg-secure-hybrid-prod > firewall-backup.json

# Export NSG rules
az network nsg show \
  --name nsg-secure-hybrid-dmz-prod \
  --resource-group rg-secure-hybrid-prod > nsg-dmz-backup.json
```

### Recovery Procedures

1. **VPN Gateway Failure**: Deploy new gateway using Terraform/Bicep
2. **Firewall Failure**: Restore from backup configuration
3. **Network Connectivity Issues**: Check NSG rules, route tables, and firewall logs

## Best Practices

1. **Security**:
   - Regularly review and update firewall rules
   - Enable threat intelligence on Azure Firewall
   - Use NSG flow logs for traffic analysis
   - Implement least privilege access

2. **Monitoring**:
   - Set up alerts for critical metrics
   - Review logs daily for anomalies
   - Use Traffic Analytics for insights
   - Monitor VPN connection health

3. **Operations**:
   - Document all configuration changes
   - Test failover scenarios regularly
   - Keep VPN device firmware updated
   - Maintain runbooks for common issues

4. **Cost Optimization**:
   - Right-size VPN Gateway SKU
   - Use appropriate firewall tier
   - Optimize log retention
   - Monitor bandwidth usage

## Additional Resources

- [Azure Firewall Rule Processing](https://learn.microsoft.com/en-us/azure/firewall/rule-processing)
- [NSG Security Rules](https://learn.microsoft.com/en-us/azure/virtual-network/network-security-groups-overview)
- [VPN Gateway Configuration](https://learn.microsoft.com/en-us/azure/vpn-gateway/vpn-gateway-about-vpn-devices)
- [Network Watcher Tools](https://learn.microsoft.com/en-us/azure/network-watcher/network-watcher-monitoring-overview)