@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Environment tag value')
param environment string = 'dev'

@description('Workload name')
param workload string = 'payment-hsm'

@description('Owner tag value')
param owner string = 'platform-team'

@description('Cost center tag value')
param costCenter string = 'CC-001'

@description('Data classification tag value')
param dataClassification string = 'Confidential'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

var vnetName = 'vnet-${workload}-${environment}'
var hsmName = 'phsm-${workload}-${environment}'

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.0.0.0/16'
      ]
    }
    subnets: [
      {
        name: 'snet-payment-hsm'
        properties: {
          addressPrefix: '10.0.0.0/24'
          delegations: [
            {
              name: 'payment-hsm-delegation'
              properties: {
                serviceName: 'Microsoft.HardwareSecurityModules/dedicatedHSMs'
              }
            }
          ]
        }
      }
    ]
  }
}

resource paymentHsm 'Microsoft.HardwareSecurityModules/dedicatedHSMs@2021-11-30' = {
  name: hsmName
  location: location
  tags: tags
  sku: {
    name: 'payShield10K_LMK1_CPS60'
  }
  properties: {
    networkProfile: {
      subnet: {
        id: '${vnet.id}/subnets/snet-payment-hsm'
      }
    }
    stampId: 'stamp1'
  }
}
