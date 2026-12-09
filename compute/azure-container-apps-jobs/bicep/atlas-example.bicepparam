using './main.bicep'

// Replace these illustrative bindings with values for the same identity and target.
param environment = 'dev'
param atlasMirror = {
  image: 'example.azurecr.io/atlas-mirror@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'
  identityId: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/mirror-prereqs/providers/Microsoft.ManagedIdentity/userAssignedIdentities/mirror'
  identityClientId: '00000000-0000-0000-0000-000000000002'
  atlasSecretUri: 'https://example.vault.azure.net/secrets/atlas-uri'
  sourceDatabase: 'sales'
  sourceCollection: 'invoices'
  workspaceId: '00000000-0000-0000-0000-000000000003'
  mirrorId: '00000000-0000-0000-0000-000000000004'
  tableName: 'Invoices'
}
