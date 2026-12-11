using './main.bicep'
param primary = {
  account: 'primary'
  pool: 'gold'
  location: 'eastus'
  resourceGroup: 'rg-primary'
  subnetId: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/virtualNetworks/east/subnets/anf'
}
param secondary = {
  account: 'secondary'
  pool: 'gold'
  location: 'westus2'
  resourceGroup: 'rg-secondary'
  subnetId: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/virtualNetworks/west/subnets/anf'
}
