using './main.bicep'

param settings = {
  site: 'chat-lz-fixture'
  plan: 'webplan'
  account: 'foundry'
  project: 'workload'
  agent_name: 'inventory'
  agent_version: '3'
  application: 'chat'
  app_client_id: 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
  registry: 'chatregistry'
  image_digest: 'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'
  vault: 'chatvault'
  login_secret: 'easy-login'
  workspace_id: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ai/providers/Microsoft.OperationalInsights/workspaces/logs'
  integration_subnet_id: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ai/providers/Microsoft.Network/virtualNetworks/spoke/subnets/integration'
  endpoint_subnet_id: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ai/providers/Microsoft.Network/virtualNetworks/spoke/subnets/endpoints'
  dns_zone_ids: {
  sites: '/subscriptions/00000000-0000-0000-0000-000000000009/resourceGroups/hub/providers/Microsoft.Network/privateDnsZones/privatelink.azurewebsites.net'
  services: '/subscriptions/00000000-0000-0000-0000-000000000009/resourceGroups/hub/providers/Microsoft.Network/privateDnsZones/privatelink.services.ai.azure.com'
  cognitive: '/subscriptions/00000000-0000-0000-0000-000000000009/resourceGroups/hub/providers/Microsoft.Network/privateDnsZones/privatelink.cognitiveservices.azure.com'
  openai: '/subscriptions/00000000-0000-0000-0000-000000000009/resourceGroups/hub/providers/Microsoft.Network/privateDnsZones/privatelink.openai.azure.com'
}
}
