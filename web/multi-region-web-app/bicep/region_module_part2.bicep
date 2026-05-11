=========

@description('App Service URL')
output appServiceUrl string = 'https://${appService.properties.defaultHostName}'

@description('SQL Server FQDN')
output sqlServerFqdn string = sqlServer.properties.fullyQualifiedDomainName

@description('VNet ID')
output vnetId string = vnet.id

@description('App Service Principal ID')
output appServicePrincipalId string = appService.identity.principalId
