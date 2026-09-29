targetScope = 'subscription'

@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'governance-team@example.com'
@description('Cost center')
param costCenter string = 'CC-GOV-002'

resource inheritTagsPolicy 'Microsoft.Authorization/policyDefinitions@2021-06-01' = {
  name: 'inherit-rg-tags-${environment}'
  properties: {
    displayName: 'Inherit Resource Group Tags'
    policyType: 'Custom'
    mode: 'Indexed'
    policyRule: {
      if: {
        allOf: [
          { field: 'tags[\'Environment\']', exists: 'false' }
        ]
      }
      then: {
        effect: 'modify'
        details: {
          roleDefinitionIds: [
            '/providers/microsoft.authorization/roleDefinitions/b24988ac-6180-42a0-ab88-20f7382dd24c'
          ]
          operations: [
            {
              operation: 'addOrReplace'
              field: 'tags[\'Environment\']'
              value: '[resourceGroup().tags[\'Environment\']]'
            }
          ]
        }
      }
    }
  }
}

output policyId string = inheritTagsPolicy.id
