using './main.bicep'

param namePrefix = 'wpsamplechange'
param bootstrapVaultName = 'kv-wp-change'
param mysqlAdminPassword = readEnvironmentVariable('MYSQL_ADMIN_PASSWORD')
param adminEmail = 'siteowner@example.com'
param owner = 'web-team'
param costCenter = 'engineering'
// Set siteEnabled = true after initializing the database user.
