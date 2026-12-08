@description('Location for all resources')
param location string = 'eastus2'

@description('Environment tag')
param environment string = 'dev'

@description('Workload name')
param workload string = 'labsvc'

@description('Owner tag')
param owner string = 'education-team@example.com'

@description('Cost center tag')
param costCenter string = 'CC-EDU-001'

@secure()
param adminPassword string

var labPlanName = 'lp-${workload}-${environment}'
var labName = 'lab-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource labPlan 'Microsoft.LabServices/labPlans@2022-08-01' = {
  name: labPlanName
  location: location
  tags: tags
  properties: {
    allowedRegions: [
      location
    ]
    defaultAutoShutdownProfile: {
      disconnectDelay: 'PT30M'
      idleDelay: 'PT15M'
      noConnectDelay: 'PT15M'
      shutdownOnIdle: 'UserAbsence'
    }
    defaultConnectionProfile: {
      clientRdpAccess: 'Public'
      clientSshAccess: 'Public'
      webRdpAccess: 'Private'
      webSshAccess: 'Private'
    }
  }
}

resource lab 'Microsoft.LabServices/labs@2022-08-01' = {
  name: labName
  location: location
  tags: tags
  properties: {
    labPlanId: labPlan.id
    title: 'Lab for ${workload}'
    description: 'Azure Lab Services lab for ${workload} (${environment})'
    securityProfile: {
      openAccess: 'Disabled'
    }
    connectionProfile: {
      clientRdpAccess: 'Public'
      clientSshAccess: 'Public'
      webRdpAccess: 'Private'
      webSshAccess: 'Private'
    }
    virtualMachineProfile: {
      adminUser: {
        username: 'labadmin'
        password: adminPassword
      }
      imageReference: {
        offer: 'WindowsServer'
        publisher: 'MicrosoftWindowsServer'
        sku: '2019-Datacenter'
        version: 'latest'
      }
      sku: {
        name: 'Classic_Fsv2_2_4GB_128_S_SSD'
        capacity: 5
      }
      createOption: 'TemplateVM'
      usageQuota: 'PT10H'
    }
  }
}

output labPlanId string = labPlan.id
output labId string = lab.id
