@description('Location for all resources')
param location string = 'eastus2'

@description('Environment tag')
param environment string = 'dev'

@description('Workload name')
param workload string = 'blueprints'

@description('Owner tag')
param owner string = 'governance-team@example.com'

@description('Cost center tag')
param costCenter string = 'CC-GOV-001'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

// Azure Blueprints is deprecated (final retirement January 31, 2027).
// The recommended migration path is to use Bicep or Terraform directly.
// This pattern documents the governance scaffolding concepts as a Resource Group.
// See: https://learn.microsoft.com/en-us/azure/governance/blueprints/overview

@description('Note about Blueprints retirement')
var retirementNote = 'Azure Blueprints retires January 31, 2027. Use template specs and deployment stacks for new governance designs.'

output retirementNote string = retirementNote
output tags object = tags
