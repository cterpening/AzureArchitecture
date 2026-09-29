// Azure Lighthouse CSP Delegation
// Pattern #150 — governance/azure-lighthouse
// Subscription-scoped deployment for cross-tenant delegation

targetScope = 'subscription'

@description('Workload tag.')
param workload string = 'lighthouse'

@description('Environment tag.')
param environment string = 'dev'

@description('Managing tenant ID (MSP/CSP).')
param managingTenantId string = '00000000-0000-0000-0000-000000000000'

@description('Principal ID in the managing tenant.')
param managingPrincipalId string = '00000000-0000-0000-0000-000000000001'

var registrationName = 'MSP Access - ${workload}-${environment}'

resource lighthouseDefinition 'Microsoft.ManagedServices/registrationDefinitions@2022-10-01' = {
  name: guid(registrationName)
  properties: {
    registrationDefinitionName: registrationName
    description: 'Delegated access for MSP to manage ${workload} in ${environment}.'
    managedByTenantId: managingTenantId
    authorizations: [
      {
        principalId: managingPrincipalId
        principalIdDisplayName: 'MSP Read-Only Team'
        roleDefinitionId: 'acdd72a7-3385-48ef-bd42-f606fba81ae7'
      }
      {
        principalId: managingPrincipalId
        principalIdDisplayName: 'MSP Operations Team'
        roleDefinitionId: 'b24988ac-6180-42a0-ab88-20f7382dd24c'
      }
    ]
  }
}

resource lighthouseAssignment 'Microsoft.ManagedServices/registrationAssignments@2022-10-01' = {
  name: guid('assignment-${workload}-${environment}')
  properties: {
    registrationDefinitionId: lighthouseDefinition.id
  }
}

output definitionId string = lighthouseDefinition.id
output assignmentId string = lighthouseAssignment.id
