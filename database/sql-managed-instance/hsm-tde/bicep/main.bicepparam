using './main.bicep'
param settings = {
  hsm: 'contosodrhsm'
  hsm_group: 'hsm-rg'
  key_name: 'sql-tde'
  bootstrap_version: '11111111111111111111111111111111'
  active_version: '22222222222222222222222222222222'
  versions: ['11111111111111111111111111111111', '22222222222222222222222222222222']
  failover_group: 'contoso-tde-group'
  entra_admin_name: 'SQL-DBAs'
  entra_admin_id: 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
  workspace_id: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/sql-dr/providers/Microsoft.OperationalInsights/workspaces/sql-security'
  primary: {
  name: 'contosotdeeast'
  location: 'eastus2'
  sql_subnet_id: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/sql-dr/providers/Microsoft.Network/virtualNetworks/east/subnets/sql'
  pe_subnet_id: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/sql-dr/providers/Microsoft.Network/virtualNetworks/east/subnets/endpoints'
  dns_zone_id: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/private-dns-east/providers/Microsoft.Network/privateDnsZones/privatelink.managedhsm.azure.net'
}
  secondary: {
  name: 'contosotdewest'
  location: 'westus2'
  sql_subnet_id: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/sql-dr/providers/Microsoft.Network/virtualNetworks/west/subnets/sql'
  pe_subnet_id: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/sql-dr/providers/Microsoft.Network/virtualNetworks/west/subnets/endpoints'
  dns_zone_id: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/private-dns-west/providers/Microsoft.Network/privateDnsZones/privatelink.managedhsm.azure.net'
}
}
