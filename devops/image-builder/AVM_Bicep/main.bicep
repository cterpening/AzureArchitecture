// This pinned AVM release is marked orphaned in the Microsoft index and remains available in MCR.
// Azure Image Builder
// Pattern #163 — devops/image-builder

import { galleryVersion } from '../bicep/gallery-policy-definition.bicep'

@description('Approved versions of this image definition. An empty list disables the policy.')
param approvedImageVersions galleryVersion[] = []

@allowed(['Audit', 'Deny'])
@description('Effect for resource-group VMs that do not use an approved version.')
param vmImagePolicyEffect string = 'Audit'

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

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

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

// The Gen2 build VM keeps its default Standard_D2ds_v4 size and the source OS disk size. The existing workload and environment provide the template name and stable suffix.
module imageTemplateAvm 'br/public:avm/res/virtual-machine-images/image-template:0.6.1' = {
  name: 'avm-${uniqueString(deployment().name, templateName, 'imageTemplate')}'
  params: {
    imageSource: {
      type: 'PlatformImage'
      publisher: 'Canonical'
      offer: '0001-com-ubuntu-server-jammy'
      sku: '22_04-lts-gen2'
      version: 'latest'
    }
    customizationSteps: [
      {
        type: 'Shell'
        name: 'harden'
        inline: [
          'sudo apt-get update -y'
          'sudo apt-get upgrade -y'
        ]
      }
    ]
    distributions: [
      {
        type: 'SharedImage'
        artifactTags: {}
        sharedImageGalleryImageDefinitionResourceId: imageDefinition.id
        runOutputName: 'ubuntu-output'
        replicationRegions: [location]
      }
    ]
    name: 'it-${workload}'
    location: location
    tags: tags
    baseTime: environment
    vmSize: 'Standard_D2ds_v4'
    osDiskSizeGB: 0
    managedIdentities: {
      userAssignedResourceIds: [
        builderIdentity.id
      ]
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource imageTemplate 'Microsoft.VirtualMachineImages/imageTemplates@2023-07-01' existing = {
  name: templateName
}

var enableGalleryPolicy = !empty(approvedImageVersions)
var policyName = 'approved-vm-images-${uniqueString(resourceGroup().id)}'

module galleryPolicy '../bicep/gallery-policy-definition.bicep' = if (enableGalleryPolicy) {
  scope: subscription()
  name: policyName
  params: {
    definitionName: policyName
  }
}

resource galleryAssignment 'Microsoft.Authorization/policyAssignments@2024-04-01' = if (enableGalleryPolicy) {
  name: 'approved-vm-images'
  properties: {
    policyDefinitionId: galleryPolicy!.outputs.id
    parameters: {
      effect: { value: vmImagePolicyEffect }
      allowedImageIds: {
        value: [for v in approvedImageVersions: '${imageDefinition.id}/versions/${v.major}.${v.minor}.${v.patch}']
      }
    }
  }
}

output galleryName string = gallery.name
output imageTemplateId string = imageTemplate.id
