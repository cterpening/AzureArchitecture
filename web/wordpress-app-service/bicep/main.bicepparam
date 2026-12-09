using './main.bicep'

param namePrefix = 'wpsamplechange'
param bootstrapVaultName = 'kv-wp-change'
// Replace the example subscription, resource group and vault with the bootstrap secret's location.
param mysqlAdminPassword = az.getSecret('00000000-0000-0000-0000-000000000000', 'rg-wordpress-dev', 'kv-wp-change', 'mysql-bootstrap-admin-password')
param adminEmail = 'siteowner@example.com'
param owner = 'web-team'
param costCenter = 'engineering'
// Set siteEnabled = true after initializing the database user.
