@description('Azure region for all resources.')
param location string = 'eastus2'

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Workload name used in resource naming.')
param workload string = 'bastion'

@description('Owner tag value.')
param owner string = 'network-team'

@description('Cost center tag value.')
param costCenter string = 'CC-000'

@description('Data classification tag value.')
param dataClassification string = 'Internal'

@description('VNet address space.')
param vnetAddressSpace string = '10.30.0.0/16'

@description('AzureBastionSubnet prefix (min /26).')
param bastionSubnetPrefix string = '10.30.0.0/26'

@description('VM workload subnet prefix.')
param vmSubnetPrefix string = '10.30.1.0/24'

@description('Azure Bastion SKU.')
@allowed(['Basic', 'Standard'])
param bastionSku string = 'Basic'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var vnetName = 'vnet-${workload}-${environment}'
var bastionPipName = 'pip-bastion-${workload}-${environment}'
var bastionName = 'bas-${workload}-${environment}'
var vmSubnetName = 'snet-vm-${workload}-${environment}'
var vmNsgName = 'nsg-vm-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource vmNsg 'Microsoft.Network/networkSecurityGroups@2023-04-01' = {
  name: vmNsgName
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'deny-inbound-internet'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        vnetAddressSpace
      ]
    }
    subnets: [
      {
        name: 'AzureBastionSubnet'
        properties: {
          addressPrefix: bastionSubnetPrefix
        }
      }
      {
        name: vmSubnetName
        properties: {
          addressPrefix: vmSubnetPrefix
          networkSecurityGroup: {
            id: vmNsg.id
          }
        }
      }
    ]
  }
}

resource bastionPip 'Microsoft.Network/publicIPAddresses@2023-04-01' = {
  name: bastionPipName
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

// For fresh deployments, the published Bastion module names the internal IP configuration IpConfAzureBastionSubnet. The original public IP, subnet and output IDs are preserved.
module bastionAvm 'br/public:avm/res/network/bastion-host:0.8.2' = {
  name: 'avm-${uniqueString(deployment().name, bastionName, 'bastion')}'
  params: {
    virtualNetworkResourceId: vnet.id
    bastionSubnetPublicIpResourceId: bastionPip.id
    enableFileCopy: false
    name: bastionName
    location: location
    tags: tags
    skuName: bastionSku
    enableTelemetry: enableAvmTelemetry
  }
}

resource bastion 'Microsoft.Network/bastionHosts@2023-04-01' existing = {
  name: bastionName
}

output bastionName string = bastion.name
output bastionDnsName string = bastion.properties.dnsName
output bastionPublicIp string = bastionPip.properties.ipAddress
output vnetId string = vnet.id
