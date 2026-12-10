targetScope = 'subscription'

@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'governance-team@example.com'
@description('Cost center')
param costCenter string = 'CC-GOV-001'

type tagPilot = {
  @minLength(1)
  @maxLength(90)
  resourceGroupName: string
  @minLength(1)
  @maxLength(512)
  tagName: string
  mode: ('audit' | 'enforce')?
}

@description('Opt into missing-tag inheritance in one existing resource group. The default selection for a target is audit.')
param tagInheritance tagPilot?

var tags = {
  Environment: environment
  Workload: 'policy-initiatives'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource requireTagsPolicy 'Microsoft.Authorization/policyDefinitions@2021-06-01' = {
  name: 'require-mandatory-tags-${environment}'
  properties: {
    displayName: 'Require Mandatory CAF Tags'
    policyType: 'Custom'
    mode: 'All'
    policyRule: {
      if: {
        allOf: [
          { field: 'tags[\'Environment\']', exists: 'false' }
        ]
      }
      then: {
        effect: 'deny'
      }
    }
  }
}

resource cafInitiative 'Microsoft.Authorization/policySetDefinitions@2021-06-01' = {
  name: 'caf-baseline-${environment}'
  properties: {
    displayName: 'CAF Baseline Initiative'
    policyType: 'Custom'
    policyDefinitions: [
      {
        policyDefinitionId: requireTagsPolicy.id
        policyDefinitionReferenceId: 'require-tags'
      }
    ]
  }
}

module tagAssignment 'tag-inheritance.bicep' = if (tagInheritance != null) {
  name: 'caf-inherit-tag-${uniqueString(deployment().name, tagInheritance.?resourceGroupName ?? '')}'
  scope: resourceGroup(tagInheritance.?resourceGroupName ?? 'unused')
  params: {
    tagName: tagInheritance.?tagName ?? ''
    mode: tagInheritance.?mode ?? 'audit'
  }
}

output initiativeId string = cafInitiative.id
