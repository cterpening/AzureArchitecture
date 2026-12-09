# Network Security Module - Testing Guide

The [Bicep entry point](bicep/main.bicep) deploys a VNet with four tier-specific subnets and NSGs. The [sample](bicep/parameters.json) leaves legacy NSG flow logging disabled. Azure stopped accepting new NSG flow logs after June 30, 2025. The existing-resource option requires a matching regional Network Watcher, storage account and workspace. [Microsoft retirement guidance](https://learn.microsoft.com/azure/network-watcher/nsg-flow-logs-overview)

The [Terraform module](README.md) provides native mock plans for the same tier layout and ingress controls.

## Connectivity Tests

### Test 1: Web Tier → App Tier (Should Allow)

```powershell
# Deploy a test VM in web subnet
vm-web: 10.0.1.10 
vm-app: 10.0.2.10

# From vm-web, test connectivity to vm-app
Test-NetConnection -ComputerName 10.0.2.10 -Port 443 -InformationLevel Detailed

# Expected: Success (TcpTestSucceeded = True)
```

### Test 2: Web Tier → Data Tier (Should Fail)

```powershell
# From vm-web, attempt direct connection to data tier
vm-data: 10.0.3.10

Test-NetConnection -ComputerName 10.0.3.10 -Port 1433 -InformationLevel Detailed

# Expected: Fail (TcpTestSucceeded = False)
# This validates network segmentation
```

### Test 3: App Tier → Data Tier (Should Allow)

```powershell
# From vm-app, test SQL connectivity
Test-NetConnection -ComputerName 10.0.3.10 -Port 1433 -InformationLevel Detailed

# Expected: Success (TcpTestSucceeded = True)
```

### Test 4: Internet → Web Tier HTTPS (Should Allow)

```bash
# From public internet
curl -v https://<app-public-ip>

# Expected: HTTP/S connection succeeds
```

### Test 5: Internet → Web Tier RDP (Should Fail)

```powershell
# Attempt RDP from internet
mstsc /v:<app-public-ip>:3389

# Expected: Connection timeout or refused
```

---

## NSG Rule Validation

### Validate Web NSG

```bash
az network nsg rule list \
  --resource-group rg-app-prod \
  --nsg-name nsg-app-web-prod \
  --query "[].{Name:name, Priority:priority, Direction:direction, Access:access, SourcePrefix:sourceAddressPrefix, DestPort:destinationPortRange}"
```

**Expected Output**:
```
Name                    Priority  Direction  Access  SourcePrefix  DestPort
AllowHTTPSInbound       100       Inbound    Allow   Internet      443
AllowHTTPInbound        110       Inbound    Allow   Internet      80
DenyRDPInbound          500       Inbound    Deny    Internet      3389
DenySSHInbound          510       Inbound    Deny    Internet      22
AllowToAppTier          200       Outbound   Allow   10.0.1.0/24   *
```

### Validate Data NSG

```bash
az network nsg rule list \
  --resource-group rg-app-prod \
  --nsg-name nsg-app-data-prod \
  --query "[].{Name:name, Priority:priority, Direction:direction, Access:access, SourcePrefix:sourceAddressPrefix, DestPort:destinationPortRange}"
```

**Expected Output**:
```
Name                      Priority  Direction  Access  SourcePrefix  DestPort
AllowSQLFromAppTier       100       Inbound    Allow   10.0.2.0/24   1433
AllowCosmosFromAppTier    110       Inbound    Allow   10.0.2.0/24   443
DenyAllInbound            1000      Inbound    Deny    *             *
```

---

## Flow Log Analysis

### Query NSG Flow Logs in Log Analytics

#### 1. View Recent Denied Flows (Security Issues)

```kusto
AzureNetworkAnalytics_CL
| where TimeGenerated > ago(24h)
| where FlowStatus_s == "D" // D = Denied
| summarize Count = count(), 
            UniqueSourceIPs = dcount(SourceIP),
            UniqueDestIPs = dcount(DestinationIP)
          by DestinationPort, Action_s
| sort by Count desc
```

#### 2. Identify Blocked RDP Attempts

```kusto
AzureNetworkAnalytics_CL
| where DestinationPort == 3389
| where FlowStatus_s == "D"
| project TimeGenerated, SourceIP, DestinationIP, Action_s, DestinationPort
| sort by TimeGenerated desc
```

#### 3. Monitor Successful Database Access

```kusto
AzureNetworkAnalytics_CL
| where DestinationPort == 1433
| where FlowStatus_s == "A" // A = Allowed
| summarize Connections = count(),
            BytesSent = sum(SentBytes_d),
            BytesReceived = sum(ReceivedBytes_d)
          by SourceIP, DestinationIP, bin(TimeGenerated, 5m)
| sort by TimeGenerated desc
```

#### 4. Traffic Volume by Direction

```kusto
AzureNetworkAnalytics_CL
| where TimeGenerated > ago(7d)
| summarize TotalBytes = sum(SentBytes_d + ReceivedBytes_d),
            FlowCount = count()
          by Direction_s, FlowStatus_s
```

---

## NSG Diagnostic Log Queries

### NSG Events

```kusto
AzureNetworkAnalytics_CL
| where Category == "NetworkSecurityGroupEvent"
| summarize Count = count() by OperationName, Action_s
```

### Rule Counter

```kusto
AzureNetworkAnalytics_CL
| where Category == "NetworkSecurityGroupRuleCounter"
| project RuleName = tostring(parse_json(Rule).name),
          HitCount = Hits_d,
          Direction = Direction_s
| top 20 by HitCount desc
```

---

## Performance Testing

### Latency Test (Web → App)

```powershell
# Run from web tier VM
$results = @()
for ($i = 1; $i -le 100; $i++) {
    $result = Test-NetConnection -ComputerName 10.0.2.10 -Port 443 -Hops 1
    $results += $result.PingReplyDetails.RoundtripTime
}

$avg = $results | Measure-Object -Average | Select-Object -ExpandProperty Average
$max = $results | Measure-Object -Maximum | Select-Object -ExpandProperty Maximum

Write-Host "Average latency: $avg ms"
Write-Host "Max latency: $max ms"
```

**Expected**: < 2ms (same region, same VNet)

### Throughput Test (iperf3)

```bash
# Server (vm-app)
iperf3 -s

# Client (vm-web)
iperf3 -c 10.0.2.10 -t 60 -R

# Expected: > 1Gbps for Standard_D2s_v3 VMs
```

---

## Security Validation

### Test NSG Deny Rules

```powershell
# Create test VM in web subnet
$vmWeb = Get-AzVM -ResourceGroupName rg-app-prod -Name vm-web

# Attempt RDP (should fail - port 3389 denied)
$scriptBlock = {
    Test-NetConnection -ComputerName 10.0.3.10 -Port 3389 -WarningAction SilentlyContinue
    Test-NetConnection -ComputerName 10.0.3.10 -Port 1433 -WarningAction SilentlyContinue
}

Invoke-AzVMRunCommand -ResourceId $vmWeb.Id -CommandId "RunPowerShellScript" -ScriptString $scriptBlock

# Results:
# Port 3389: False (Blocked by NSG rule DenyRDPInbound)
# Port 1433: False (Only app tier should reach data tier)
```

---

## Compliance Validation

### Bicep Validation

```bash
# Run offline regression checks from the repository root
python networking/network-security-module/bicep/tests/validate.py --bicep bicep

# Run the following Azure check from networking/network-security-module/bicep

# Validate against schema
az deployment group validate \
  --resource-group rg-app-prod \
  --template-file main.bicep \
  --parameters parameters.json
```

### CAF Checklist

- [x] NSG rules documented in matrix
- [x] Service endpoints enabled for PaaS
- [x] Diagnostic logging configured
- [ ] Existing flow logs verified in the deployment environment
- [x] Network segmentation by tier
- [x] Least privilege access rules
- [x] Tags applied to all resources
- [x] IaC (Bicep) fully parameterized

---

## Remediation Steps

If tests fail:

### RDP Blocked but Should Be Allowed
```bash
# Check NSG rules
az network nsg rule list --resource-group rg-app-prod --nsg-name nsg-app-web-prod

# If RDP rule missing, add it
az network nsg rule create \
  --resource-group rg-app-prod \
  --nsg-name nsg-app-web-prod \
  --name AllowRDPFromMgmt \
  --priority 520 \
  --direction Inbound \
  --access Allow \
  --protocol Tcp \
  --destination-port-ranges 3389 \
  --source-address-prefixes 10.0.4.0/24
```

### Database Connection Fails
```bash
# Verify data subnet NSG allows from app tier
az network nsg rule list --resource-group rg-app-prod --nsg-name nsg-app-data-prod

# If SQL rule missing, add it
az network nsg rule create \
  --resource-group rg-app-prod \
  --nsg-name nsg-app-data-prod \
  --name AllowSQLFromAppTier \
  --priority 100 \
  --direction Inbound \
  --access Allow \
  --protocol Tcp \
  --destination-port-ranges 1433 \
  --source-address-prefixes 10.0.2.0/24
```

---

## Monitoring Dashboard

Create a Log Analytics dashboard to monitor network health:

```kusto
// All denied flows (potential attacks/misconfigurations)
AzureNetworkAnalytics_CL
| where FlowStatus_s == "D"
| summarize DeniedFlows = count() by bin(TimeGenerated, 5m)
| render barchart

// Top source IPs being blocked
AzureNetworkAnalytics_CL
| where FlowStatus_s == "D"
| summarize BlockedAttempts = count() by SourceIP
| top 10 by BlockedAttempts
```

---

## Test Checklist

- [ ] Web → App connectivity (port 443): **PASS**
- [ ] Web → Data connectivity (port 1433): **BLOCKED**
- [ ] App → Data connectivity (port 1433): **PASS**
- [ ] Internet → Web HTTPS: **PASS**
- [ ] Internet → Web RDP: **BLOCKED**
- [ ] NSG rules documented: **COMPLETE**
- [ ] Flow logs queryable: **WORKING**
- [ ] Diagnostics in Log Analytics: **ENABLED**
- [ ] CAF compliance: **VERIFIED**
