# Virtual Network - CAF Operational Excellence Pillar Assessment

**Date**: 2026-05-07  
**Component**: Virtual Network Module (Bicep)  
**CAF Pillar**: Operational Excellence  
**Status**: 🔴 Critical Gaps - 2/10 checks passed

---

## Checklist Results

### ✅ Compliant
- [x] VNet created with address space configured
- [x] Subnets defined with address prefixes
- [x] Tagging strategy applied

### ❌ Not Implemented
- [ ] **Network Security Groups (NSGs)** - Created but EMPTY (no rules)
- [ ] **DNS configuration** - No custom DNS settings
- [ ] **Network segmentation** - Only single subnet; no tier separation
- [ ] **NSG rules** - No inbound/outbound rules defined
- [ ] **DDoS protection** - Not enabled
- [ ] **Service endpoints** - No VNet service endpoints
- [ ] **Private endpoints** - Not configured
- [ ] **Diagnostic logging** - No flow logs or NSG diagnostics
- [ ] **Network monitoring** - No Network Watcher integration
- [ ] **VNet peering configuration** - Not documented or implemented

---

## Gaps Analysis

### Critical Issues (High Priority)
1. **NSG Created But Empty** - No security rules means OPEN access (major security risk)
2. **No Network Segmentation** - Single subnet = no isolation between tiers
3. **No Diagnostic Logging** - Network issues not traceable; compliance violations undetected
4. **DNS Not Configured** - May cause service discovery issues

### Important Issues (Medium Priority)
5. **No Service Endpoints** - PaaS services still traverse public internet
6. **No Private Endpoints** - No network isolation for Azure services
7. **No DDoS Protection** - Unprotected against DDoS attacks

### Design Issues (Low Priority)
8. **No VNet Peering** - Hub-spoke patterns require manual peering configuration
9. **No Network Monitoring** - Performance issues not visible

---

## CAF Operational Excellence Framework Alignment

**Domain**: Operational Excellence  
**Required Standards**:
- ❌ Network segmentation (MISSING - only 1 subnet)
- ❌ NSG rules applied (MISSING - NSG empty)
- ❌ Monitoring and logging enabled (MISSING)
- ❌ Documented network architecture (MISSING)
- ❌ DDoS protection (MISSING)
- ⚠️ Network automation/IaC (PARTIAL - no parameters for segments)

---

## Critical Finding: NSG Created But Empty

The current code creates an NSG with **zero security rules**:

```bicep
resource nsg 'Microsoft.Network/networkSecurityGroups@2021-02-01' = {
  name: nsgName
  location: location
  properties: {
    securityRules: []  // ← EMPTY! No protection
  }
  tags: tags
}
```

**Risk**: Any subnet using this NSG is **completely open** (allows all inbound/outbound traffic).

---

## Recommended Code Changes

### 1. Multi-Subnet Network Segmentation

```bicep
param location string
param vnetName string
param addressSpace string
param environment string
param tags object

var subnets = [
  {
    name: 'web-subnet'
    prefix: '10.0.1.0/24'
    purpose: 'Application servers (App Service, Web tier)'
  }
  {
    name: 'app-subnet'
    prefix: '10.0.2.0/24'
    purpose: 'Application logic (middle tier)'
  }
  {
    name: 'data-subnet'
    prefix: '10.0.3.0/24'
    purpose: 'Databases (SQL, Cosmos, Storage endpoints)'
  }
  {
    name: 'mgmt-subnet'
    prefix: '10.0.4.0/24'
    purpose: 'Management and monitoring services'
  }
]

resource vnet 'Microsoft.Network/virtualNetworks@2021-02-01' = {
  name: vnetName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        addressSpace
      ]
    }
    subnets: [for subnet in subnets: {
      name: subnet.name
      properties: {
        addressPrefix: subnet.prefix
        networkSecurityGroup: {
          id: nsg[subnet.name].id
        }
        serviceEndpoints: [
          {
            service: 'Microsoft.Storage'
          }
          {
            service: 'Microsoft.Sql'
          }
          {
            service: 'Microsoft.KeyVault'
          }
        ]
      }
    }]
  }
  tags: tags
}
```

### 2. NSG with Properly Defined Rules

```bicep
// Web Subnet NSG - allows HTTP/HTTPS inbound
resource webNsg 'Microsoft.Network/networkSecurityGroups@2021-02-01' = {
  name: '${vnetName}-web-nsg'
  location: location
  properties: {
    securityRules: [
      {
        name: 'AllowHTTP'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '80'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
      {
        name: 'AllowHTTPS'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 110
          direction: 'Inbound'
        }
      }
      {
        name: 'DenyRDP'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '3389'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Deny'
          priority: 1000
          direction: 'Inbound'
        }
      }
      {
        name: 'AllowToAppSubnet'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '10.0.1.0/24'
          destinationAddressPrefix: '10.0.2.0/24'
          access: 'Allow'
          priority: 200
          direction: 'Outbound'
        }
      }
    ]
  }
  tags: tags
}

// Data Subnet NSG - restrictive, only from app subnet
resource dataNsg 'Microsoft.Network/networkSecurityGroups@2021-02-01' = {
  name: '${vnetName}-data-nsg'
  location: location
  properties: {
    securityRules: [
      {
        name: 'AllowFromAppSubnet'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '1433'  // SQL Server
          sourceAddressPrefix: '10.0.2.0/24'
          destinationAddressPrefix: '10.0.3.0/24'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
      {
        name: 'DenyAll'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Deny'
          priority: 1000
          direction: 'Inbound'
        }
      }
    ]
  }
  tags: tags
}
```

### 3. Enable DNS Configuration

```bicep
param customDnsServers array = []

resource vnet 'Microsoft.Network/virtualNetworks@2021-02-01' = {
  name: vnetName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [addressSpace]
    }
    dhcpOptions: {
      dnsServers: !empty(customDnsServers) ? customDnsServers : []
    }
    subnets: [
      // ... subnet definitions
    ]
  }
  tags: tags
}
```

### 4. Enable NSG Flow Logs & Diagnostics

```bicep
resource nsgFlowLogs 'Microsoft.Network/networkWatchers/flowLogs@2021-02-01' = {
  name: 'NetworkWatcher_${location}/flow-logs-${vnetName}'
  properties: {
    targetResourceId: nsg.id
    storageId: storageAccountId
    enabled: true
    retentionPolicy: {
      enabled: true
      days: 30
    }
    flowAnalyticsConfiguration: {
      networkWatcherFlowAnalyticsConfiguration: {
        enabled: true
        workspaceResourceId: logAnalyticsWorkspaceId
        trafficAnalyticsInterval: 10
      }
    }
  }
}

resource nsgDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${nsgName}-diagnostics'
  scope: nsg
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'NetworkSecurityGroupEvent'
        enabled: true
      }
      {
        category: 'NetworkSecurityGroupRuleCounter'
        enabled: true
      }
    ]
  }
}
```

### 5. Add DDoS Protection

```bicep
param enableDdosProtection bool = true
param ddosProtectionPlanId string = ''

resource vnet 'Microsoft.Network/virtualNetworks@2021-02-01' = {
  name: vnetName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [addressSpace]
    }
    enableDdosProtection: enableDdosProtection
    ddosProtectionPlan: enableDdosProtection && !empty(ddosProtectionPlanId) ? {
      id: ddosProtectionPlanId
    } : null
    subnets: [
      // ... subnet definitions
    ]
  }
  tags: tags
}
```

### 6. Private Link Configuration

```bicep
resource privateEndpoint 'Microsoft.Network/privateEndpoints@2021-02-01' = {
  name: 'pe-${databaseServerName}'
  location: location
  properties: {
    subnet: {
      id: dataSubnetId
    }
    privateLinkServiceConnections: [
      {
        name: 'sql-connection'
        properties: {
          privateLinkServiceId: sqlServerResourceId
          groupIds: [
            'sqlServer'
          ]
        }
      }
    ]
  }
  tags: tags
}
```

---

## Testing & Validation

### Network Connectivity Tests
```powershel