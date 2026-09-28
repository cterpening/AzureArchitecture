@description('Azure region.')
param location string = 'eastus2'

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Workload name.')
param workload string = 'bot'

@description('Owner tag.')
param owner string = 'ai-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@description('Microsoft App (client) ID for the bot.')
param microsoftAppId string = '00000000-0000-0000-0000-000000000000'

@description('Bot SKU (F0 or S1).')
@allowed(['F0', 'S1'])
param sku string = 'F0'

@description('Bot messaging endpoint URL.')
param endpoint string = 'https://placeholder.azurewebsites.net/api/messages'

var botName = 'bot-${workload}-${environment}'
var workspaceName = 'log-${workload}-${environment}'
var appInsightsName = 'appi-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: workspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appInsightsName
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalyticsWorkspace.id
  }
}

resource botService 'Microsoft.BotService/botServices@2022-09-15' = {
  name: botName
  location: 'global'
  tags: tags
  sku: {
    name: sku
  }
  kind: 'registration'
  properties: {
    displayName: botName
    endpoint: endpoint
    msaAppId: microsoftAppId
    developerAppInsightKey: appInsights.properties.InstrumentationKey
    developerAppInsightsApplicationId: appInsights.properties.AppId
  }
}

output botName string = botService.name
output workspaceId string = logAnalyticsWorkspace.id
output appInsightsId string = appInsights.id
