using 'main.bicep'

param profileName = 'replace-with-unique-profile'
param gatewayOrigins = {
  primaryPublicIpId: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/east/providers/Microsoft.Network/publicIPAddresses/east-pip'
  secondaryPublicIpId: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/west/providers/Microsoft.Network/publicIPAddresses/west-pip'
  listenerHost: 'shop.example.org'
  probePath: '/ready'
  probePort: 8443
  dnsTtl: 45
}
