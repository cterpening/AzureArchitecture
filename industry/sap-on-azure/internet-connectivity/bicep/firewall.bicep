import { edgeConfig } from './types.bicep'
param edge edgeConfig
var parts = split(edge.firewall_policy_id,'/')
resource policy 'Microsoft.Network/firewallPolicies@2024-05-01' existing = { name: parts[8] }
func network(name string, sources string[], targets string[], port string) object => {
  name: name
  ruleType: 'NetworkRule'
  ipProtocols: ['TCP']
  sourceAddresses: sources
  destinationAddresses: targets
  destinationPorts: [port]
}
resource group 'Microsoft.Network/firewallPolicies/ruleCollectionGroups@2024-05-01' = {
  parent: policy
  name: '${edge.name}-sap'
  properties: {
    priority: edge.rule_group_priority
    ruleCollections: [
      {
        name: 'sap-support'
        priority: 100
        ruleCollectionType: 'FirewallPolicyNatRuleCollection'
        action: { type: 'DNAT' }
        rules: [{
          ruleType: 'NatRule'
          name: 'support-snc'
          ipProtocols: ['TCP']
          sourceAddresses: edge.vendor_networks
          destinationAddresses: [edge.firewall_public_ip]
          destinationPorts: ['3299']
          translatedAddress: edge.router_ip
          translatedPort: '3299'
        }]
      }
      {
        name: 'private-and-snc'
        priority: 200
        ruleCollectionType: 'FirewallPolicyFilterRuleCollection'
        action: { type: 'Allow' }
        rules: [
          network('router-to-support', [edge.router_ip], edge.vendor_networks, '3299')
          network('router-to-sap', [edge.router_ip], edge.sap_app_ips, '3200')
          network('connector-to-sap', [edge.connector_ip], edge.sap_app_ips, '44300')
        ]
      }
      {
        name: 'btp'
        priority: 300
        ruleCollectionType: 'FirewallPolicyFilterRuleCollection'
        action: { type: 'Allow' }
        rules: [{
          name: 'connector-tunnel'
          ruleType: 'ApplicationRule'
          sourceAddresses: [edge.connector_ip]
          targetFqdns: edge.btp_hosts
          protocols: [{ protocolType: 'Https', port: 443 }]
        }]
      }
    ]
  }
}
