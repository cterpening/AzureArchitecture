using './main.bicep'
param sqlServerLayout = {
  resourceGroup: 'rg-sql-storage'
  account: 'anf-sql'
  pool: 'premium'
  location: 'eastus2'
  zone: '1'
  subnetId: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/virtualNetworks/database/subnets/anf'
  prefix: 'ledger'
  dataGiB: 512
  logGiB: 128
}
