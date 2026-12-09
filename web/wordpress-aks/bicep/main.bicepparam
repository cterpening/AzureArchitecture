using './main.bicep'

param namePrefix = 'wpakschange'
param vaultName = 'kv-wp-aks-change'
param privateEndpointSubnetId = '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-aks/providers/Microsoft.Network/virtualNetworks/vnet-aks/subnets/private-endpoints'
param aksOidcIssuerUrl = 'https://example.invalid/replace-with-actual-issuer/'
param mysqlAdminPassword = az.getSecret('00000000-0000-0000-0000-000000000001', 'rg-wordpress-aks', 'kv-wp-aks-change', 'mysql-bootstrap-password')
param owner = 'web-team'
param costCenter = 'engineering'
