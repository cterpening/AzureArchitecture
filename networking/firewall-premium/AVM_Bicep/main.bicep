// Azure Firewall Premium
// Pattern #160 — networking/firewall-premium

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'fwpremium'

@description('Owner tag.')
param owner string = 'network-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var vnetName = 'vnet-${workload}-${environment}'
var fwName = 'afw-${workload}-${environment}'
var fwPolicyName = 'afwp-${workload}-${environment}'
var pipName = 'pip-fw-${workload}-${environment}'
var workspaceName = 'log-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: workspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 90
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2022-07-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: ['10.0.0.0/16']
    }
    subnets: [
      {
        name: 'AzureFirewallSubnet'
        properties: {
          addressPrefix: '10.0.1.0/26'
        }
      }
    ]
  }
}

resource pip 'Microsoft.Network/publicIPAddresses@2022-07-01' = {
  name: pipName
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

// Firewall threat intelligence defaults to Alert with an empty allowlist. For enabled Firewall Insights the module uses 365-day retention unless the starter specifies another value.
module fwPolicyAvm 'br/public:avm/res/network/firewall-policy:0.4.0' = {
  name: 'avm-${uniqueString(deployment().name, fwPolicyName, 'fwPolicy')}'
  params: {
    threatIntelMode: 'Alert'
    tier: 'Premium'
    name: fwPolicyName
    location: location
    tags: tags
    intrusionDetection: {
      mode: 'Alert'
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource fwPolicy 'Microsoft.Network/firewallPolicies@2022-07-01' existing = {
  name: fwPolicyName
}

resource fw 'Microsoft.Network/azureFirewalls@2022-07-01' = {
  name: fwName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'AZFW_VNet'
      tier: 'Premium'
    }
    firewallPolicy: {
      id: fwPolicy.id
    }
    ipConfigurations: [
      {
        name: 'primary'
        properties: {
          subnet: {
            id: '${vnet.id}/subnets/AzureFirewallSubnet'
          }
          publicIPAddress: {
            id: pip.id
          }
        }
      }
    ]
  }
  dependsOn: [
    fwPolicyAvm
  ]
}

output firewallPrivateIp string = fw.properties.ipConfigurations[0].properties.privateIPAddress
output firewallId string = fw.id
