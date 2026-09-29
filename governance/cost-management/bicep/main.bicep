// Azure Cost Management + Budgets
// Pattern #149 — governance/cost-management
// NOTE: Bicep consumption budget requires resource group scope

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'costmgmt'

@description('Owner tag.')
param owner string = 'finance-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@description('Monthly budget amount in USD.')
param monthlyBudgetAmount int = 1000

@description('Alert email address.')
param budgetAlertEmail string = 'finops@contoso.com'

var budgetName = 'budget-${workload}-${environment}-monthly'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource budget 'Microsoft.Consumption/budgets@2021-10-01' = {
  name: budgetName
  properties: {
    category: 'Cost'
    amount: monthlyBudgetAmount
    timeGrain: 'Monthly'
    timePeriod: {
      startDate: '2025-01-01'
      endDate: '2030-12-01'
    }
    notifications: {
      ForecastedAt80: {
        enabled: true
        operator: 'GreaterThan'
        threshold: 80
        thresholdType: 'Forecasted'
        contactEmails: [
          budgetAlertEmail
        ]
      }
      ActualAt100: {
        enabled: true
        operator: 'GreaterThan'
        threshold: 100
        thresholdType: 'Actual'
        contactEmails: [
          budgetAlertEmail
        ]
      }
    }
  }
}

output budgetId string = budget.id
