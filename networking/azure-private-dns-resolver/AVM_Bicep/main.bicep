@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'network-team@example.com'
@description('Cost center')
param costCenter string = 'CC-NET-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'privdns'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: 'vnet-privdns-${environment}'
  location: location
  tags: tags
  properties: {
    addressSpace: { addressPrefixes: ['10.0.0.0/16'] }
    subnets: [
      {
        name: 'snet-dns-inbound'
        properties: {
          addressPrefix: '10.0.1.0/28'
          delegations: [
            {
              name: 'dns-delegation'
              properties: {
                serviceName: 'Microsoft.Network/dnsResolvers'
              }
            }
          ]
        }
      }
      {
        name: 'snet-dns-outbound'
        properties: {
          addressPrefix: '10.0.2.0/28'
          delegations: [
            {
              name: 'dns-delegation'
              properties: {
                serviceName: 'Microsoft.Network/dnsResolvers'
              }
            }
          ]
        }
      }
    ]
  }
}

module dnsResolverAvm 'br/public:avm/res/network/dns-resolver:0.5.8' = {
  name: 'avm-${uniqueString(deployment().name, 'dnsresolver-${environment}', 'dnsResolver')}'
  params: {
    virtualNetworkResourceId: vnet.id
    name: 'dnsresolver-${environment}'
    location: location
    tags: tags
    enableTelemetry: enableAvmTelemetry
  }
}

resource dnsResolver 'Microsoft.Network/dnsResolvers@2022-07-01' existing = {
  name: 'dnsresolver-${environment}'
}

output dnsResolverId string = dnsResolver.id
