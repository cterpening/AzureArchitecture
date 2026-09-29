// Azure Image Builder
// Pattern #163 — devops/image-builder

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'imgbuilder'

@description('Owner tag.')
param owner string = 'platform-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

var galleryName = replace('sig${workload}${environment}', '-', '')
var templateName = 'it-${workload}-${environment}'
var identityName = 'id-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource builderIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: identityName
  location: location
  tags: tags
}

resource gallery 'Microsoft.Compute/galleries@2022-08-03' = {
  name: galleryName
  location: location
  tags: tags
  properties: {
    description: 'Shared image gallery for ${workload}'
  }
}

resource imageDefinition 'Microsoft.Compute/galleries/images@2022-08-03' = {
  parent: gallery
  name: 'ubuntu-22-04-lts'
  location: location
  tags: tags
  properties: {
    osType: 'Linux'
    osState: 'Generalized'
    identifier: {
      publisher: 'myorg'
      offer: 'ubuntu-server'
      sku: '22-04-lts-hardened'
    }
    recommended: {
      vCPUs: {
        min: 2
        max: 8
      }
      memory: {
        min: 4
        max: 32
      }
    }
  }
}

resource imageTemplate 'Microsoft.VirtualMachineImages/imageTemplates@2023-07-01' = {
  name: templateName
  location: location
  tags: tags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${builderIdentity.id}': {}
    }
  }
  properties: {
    source: {
      type: 'PlatformImage'
      publisher: 'Canonical'
      offer: '0001-com-ubuntu-server-jammy'
      sku: '22_04-lts-gen2'
      version: 'latest'
    }
    customize: [
      {
        type: 'Shell'
        name: 'harden'
        inline: [
          'sudo apt-get update -y'
          'sudo apt-get upgrade -y'
        ]
      }
    ]
    distribute: [
      {
        type: 'SharedImage'
        galleryImageId: imageDefinition.id
        runOutputName: 'ubuntu-output'
        replicationRegions: [location]
      }
    ]
  }
}

output galleryName string = gallery.name
output imageTemplateId string = imageTemplate.id
