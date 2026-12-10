targetScope = 'subscription'

param definitionName string

@minValue(0)
@maxValue(2147483647)
type versionComponent = int

@export()
type galleryVersion = {
  major: versionComponent
  minor: versionComponent
  patch: versionComponent
}

var policy = loadJsonContent('../terraform/gallery-policy.json')

resource definition 'Microsoft.Authorization/policyDefinitions@2023-04-01' = {
  name: definitionName
  properties: {
    displayName: 'Require approved gallery image versions for VMs'
    policyType: 'Custom'
    mode: 'All'
    parameters: policy.parameters
    policyRule: {
      if: {
        allOf: [
          {
            field: 'type'
            equals: 'Microsoft.Compute/virtualMachines'
          }
          {
            anyOf: [
              { field: 'Microsoft.Compute/imageId', exists: 'false' }
              { field: 'Microsoft.Compute/imageId', notIn: '[parameters(\'allowedImageIds\')]' }
              { field: 'Microsoft.Compute/virtualMachines/storageProfile.osDisk.createOption', exists: 'false' }
              { field: 'Microsoft.Compute/virtualMachines/storageProfile.osDisk.createOption', notEquals: 'FromImage' }
            ]
          }
        ]
      }
      then: { effect: '[parameters(\'effect\')]' }
    }
  }
}

output id string = definition.id
