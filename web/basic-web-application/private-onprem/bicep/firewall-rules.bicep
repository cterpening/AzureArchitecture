param policyName string
param name string
param priority int
param source string
param blobHost string
param vaultHost string
param sqlHost string
resource policy 'Microsoft.Network/firewallPolicies@2024-05-01' existing = {name:policyName}
resource rules 'Microsoft.Network/firewallPolicies/ruleCollectionGroups@2024-05-01' = {
  parent:policy
  name:'private-${name}'
  properties:{priority:priority,ruleCollections:[{
    name:'integration-to-private-data'
    priority:100
    ruleCollectionType:'FirewallPolicyFilterRuleCollection'
    action:{type:'Allow'}
    rules:[
      {name:'https-paas',ruleType:'ApplicationRule',sourceAddresses:[source],targetFqdns:[blobHost,vaultHost],protocols:[{protocolType:'Https',port:443}]}
      {name:'sql-proxy',ruleType:'ApplicationRule',sourceAddresses:[source],targetFqdns:[sqlHost],protocols:[{protocolType:'Mssql',port:1433}]}
    ]
  }]}
}
