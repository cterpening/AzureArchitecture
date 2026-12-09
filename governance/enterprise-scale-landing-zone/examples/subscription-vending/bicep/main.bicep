targetScope = 'managementGroup'

@sealed()
type approvedRequest = {
  requestId: string
  mode: 'create' | 'adopt'
  alias: string
  displayName: string
  managementGroup: string
  location: string
  subscriptionId: string
  billingScope: string
  appGroupId: string
  tags: object
  budgetAmount: int
  budgetStart: string
  budgetEmail: string
}
param request approvedRequest

// AVM requires the management group name, without the ARM resource ID prefix.
module vending 'br/public:avm/ptn/lz/sub-vending:0.8.0' = {
  name: 'vend-${request.requestId}'
  params: {
    subscriptionAliasEnabled: request.mode == 'create'
    subscriptionAliasName: request.mode == 'create' ? request.alias : ''
    subscriptionDisplayName: request.displayName
    subscriptionBillingScope: request.billingScope
    existingSubscriptionId: request.subscriptionId
    subscriptionManagementGroupId: request.managementGroup
    subscriptionManagementGroupAssociationEnabled: true
    subscriptionTags: request.tags
    budgetName: 'budget-${request.alias}'
    budgetAmount: request.budgetAmount
    budgetStartDate: request.budgetStart
    budgetContactEmails: [request.budgetEmail]
    budgetContactRoles: []
    budgetThresholdType: 'Actual'
    budgetThresholds: [80]
    resourceProviders: {}
    enableTelemetry: false
  }
}

module application 'handoff.bicep' = {
  name: 'handoff-${request.requestId}'
  params: {
    subscriptionId: vending.outputs.subscriptionId
    name: 'rg-${request.alias}-app'
    location: request.location
    appGroupId: request.appGroupId
    tags: request.tags
  }
}

output subscriptionId string = vending.outputs.subscriptionId
output applicationResourceGroup string = application.outputs.resourceGroupId
