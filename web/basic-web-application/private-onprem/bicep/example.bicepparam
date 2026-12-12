using './main.bicep'
param name = 'exampleweb01'
param location = 'eastus2'
param onpremCidr = '192.168.10.0/24'
param sqlAdmin = {login:'Private SQL Administrators',objectId:'00000000-0000-4000-8000-000000000001'}
param hub = {
  resourceGroup:'rg-hybrid-hub'
  vnetName:'vnet-hybrid-hub'
  firewallIp:'10.1.0.4'
  resolverIp:'10.1.1.4'
  ruleGroupPriority:450
  firewallPolicyId:'/subscriptions/00000000-0000-4000-8000-000000000000/resourceGroups/rg-hybrid-hub/providers/Microsoft.Network/firewallPolicies/hybrid'
}
// param existingZoneGroup = 'rg-existing-private-dns'
