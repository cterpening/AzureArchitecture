443'
          sourceAddressPrefix: webSubnetPrefix
          destinationAddressPrefix: 'AzureMonitor'
          access: 'Allow'
          priority: 220
          direction: 'Outbound'
          description: 'Allow Azure Monitor for logging'
        }
      }
      // Outbound: Deny to Internet by default (restrict to necessary services)
      {
        name: 'DenyInternetOutbound'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: webSubnetPrefix
          destinationAddressPrefix: 'Internet'
          access: 'Deny'
          priority: 1000
          direction: 'Outbound'
          description: 'Deny internet outbound (whitelist only necessary services)'
        }
      }
    ]
  }
}

// ============================================================================
// NETWORK SECURITY GROUPS - APP TIER
// ============================================================================
// Allow: Communication from web tier and to data tier
// Deny: Internet access, inter-app communication

resource nsgApp 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: nsgAppName
  location: location
  tags: commonTags
  properties: {
    securityRules: [
      // Inbound: Allow from Web Tier
      {
        name: 'AllowFromWebTier'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: webSubnetPrefix
          destinationAddressPrefix: appSubnetPrefix
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
          description: 'Allow traffic from web tier'
        }
      }
      // Inbound: Allow from Management Subnet
      {
        name: 'AllowFromManagement'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: managementSubnetPrefix
          destinationAddressPrefix: appSubnetPrefix
          access: 'Allow'
          priority: 110
          direction: 'Inbound'
          description: 'Allow traffic from management subnet'
        }
      }
      // Inbound: Deny all other inbound
      {
        name: 'DenyAllInbound'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Deny'
          priority: 1000
          direction: 'Inbound'
          description: 'Default deny all inbound'
        }
      }
      // Outbound: Allow to Data Tier
      {
        name: 'AllowToDataTier'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '1433'
          sourceAddressPrefix: appSubnetPrefix
          destinationAddressPrefix: dataSubnetPrefix
          access: 'Allow'
          priority: 200
          direction: 'Outbound'
          description: 'Allow database access (SQL)'
        }
      }
      // Outbound: Allow to Key Vault
      {
        name: 'AllowToKeyVault'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: appSubnetPrefix
          destinationAddressPrefix: 'AzureCloud'
          access: 'Allow'
          priority: 210
          direction: 'Outbound'
          description: 'Allow Key Vault access'
        }
      }
      // Outbound: Allow to Storage
      {
        name: 'AllowToStorage'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: appSubnetPrefix
          destinationAddressPrefix: 'Storage'
          access: 'Allow'
          priority: 220
          direction: 'Outbound'
          description: 'Allow Azure Storage access'
        }
      }
      // Outbound: Allow to Azure Monitor
      {
        name: 'AllowToAzureMonitor'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: appSubnetPrefix
          destinationAddressPrefix: 'AzureMonitor'
          access: 'Allow'
          priority: 230
          direction: 'Outbound'
          description: 'Allow Azure Monitor for logging'
        }
      }
    ]
  }
}

// ============================================================================
// NETWORK SECURITY GROUPS - DATA TIER
// ============================================================================
// Allow: Only from app tier (strict isolation)
// Deny: Everything else

resource nsgData 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: nsgDataName
  location: location
  tags: commonTags
  properties: {
    securityRules: [
      // Inbound: Allow SQL (1433) from App Tier
      {
        name: 'AllowSQLFromAppTier'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '1433'
          sourceAddressPrefix: appSubnetPrefix
          destinationAddressPrefix: dataSubnetPrefix
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
          description: 'Allow SQL Server access from app tier'
        }
      }
      // Inbound: Allow Cosmos DB (443) from App Tier
      {
        name: 'AllowCosmosFromAppTier'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: appSubnetPrefix
          destinationAddressPrefix: dataSubnetPrefix
          access: 'Allow'
          priority: 110
          direction: 'Inbound'
          description: 'Allow Cosmos DB access from app tier'
        }
      }
      // Inbound: Deny all other inbound (restrictive)
      {
        name: 'DenyAllInbound'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Deny'
          priority: 1000
          direction: 'Inbound'
          description: 'Default deny all inbound (strict data isolation)'
        }
      }
      // Outbound: Allow to Azure Monitor only
      {
        name: 'AllowToAzureMonitor'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: dataSubnetPrefix
          destinationAddressPrefix: 'AzureMonitor'
          access: 'Allow'
          priority: 200
          direction: 'Outbound'
          description: 'Allow Azure Monitor for diagnostics'
        }
      }
    ]
  }
}

// ============================================================================
// NETWORK SECURITY GROUPS - MANAGEMENT
// ============================================================================
// Allow: Limited access for administrative tasks
// Deny: Outbound internet by default

resource nsgMgmt 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: nsgMgmtName
  location: location
  tags: commonTags
  properties: {
    securityRules: [
      // Inbound: Allow RDP from specific IP (if provided)
      {
        name: 'AllowRDPFromSpecificIP'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '3389'
          sourceAddressPrefix: !empty(managementSourceIp) ? managementSourceIp : '255.255.255.255/32' // /32 effectively blocks if not specified
          destinationAddressPrefix: managementSubnetPrefix
          access: !empty(managementSourceIp) ? 'Allow' : 'Deny'
          priority: 100
          direction: 'Inbound'
          description: 'Allow RDP from management IP'
        }
      }
      // Inbound: Deny all other inbound
      {
        name: 'DenyAllInbound'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Deny'
          priority: 1000
          direction: 'Inbound'
          description: 'Default deny all inbound'
        }
      }
      // Outbound: Allow Azure services (storage, keyvault, etc.)
      {
        name: 'AllowToAzureServices'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: managementSubnetPrefix
          destinationAddressPrefix: 'AzureCloud'
          access: 'Allow'
          priority: 200
          direction: 'Outbound'
          description: 'Allow access to Azure services'
        }
      }
    ]
  }
}

// ============================================================================
// DIAGNOSTIC SETTINGS FOR NSGs
// ============================================================================

resource nsgWebDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if