param publicZoneName string
param publicZoneResourceGroup string
param recordLabel string
param frontDoorHostname string
param gatewayPrivateIpv4 string
param resolverVnetId string
param tags object

func allCharacters(value string, allowed string) bool => empty(filter(range(0, length(value)), i => !contains(allowed, substring(value, i, 1))))
func validLabel(label string) bool => length(label) >= 1 && length(label) <= 63 && !startsWith(label, '-') && !endsWith(label, '-') && allCharacters(label, 'abcdefghijklmnopqrstuvwxyz0123456789-')
var domain = split(publicZoneName, '.')
var target = split(frontDoorHostname, '.')
var octets = split(gatewayPrivateIpv4, '.')
var canonicalIpv4 = parseCidr('${gatewayPrivateIpv4}/32').network == gatewayPrivateIpv4 && length(octets) == 4
var classB = startsWith(gatewayPrivateIpv4, '172.') ? (int(octets[1]) >= 16 && int(octets[1]) <= 31) : false
var validPrivate = canonicalIpv4 && (startsWith(gatewayPrivateIpv4, '10.') || startsWith(gatewayPrivateIpv4, '192.168.') || classB)
var fqdn = '${recordLabel}.${publicZoneName}'
var validName = length(domain) >= 2 && length(fqdn) <= 253 && validLabel(recordLabel) && empty(filter(domain, part => !validLabel(part)))
var validTarget = (length(target) == 3 || length(target) == 4) && endsWith(frontDoorHostname, '.azurefd.net') && empty(filter(target, part => !validLabel(part)))
var checkedName = validName && validTarget && validPrivate && !empty(publicZoneResourceGroup) ? fqdn : fail('Invalid split DNS hostname or private gateway address.')

resource privateZone 'Microsoft.Network/privateDnsZones@2024-06-01' = {
  name: checkedName
  location: 'global'
  tags: tags
}
resource privateRecord 'Microsoft.Network/privateDnsZones/A@2024-06-01' = {
  parent: privateZone
  name: '@'
  properties: { ttl: 300, aRecords: [{ ipv4Address: gatewayPrivateIpv4 }] }
}
resource link 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = {
  parent: privateZone
  name: 'resolver-hub'
  location: 'global'
  tags: tags
  properties: { registrationEnabled: false, virtualNetwork: { id: resolverVnetId } }
}
module publicRecord './public-app-record.bicep' = {
  scope: resourceGroup(publicZoneResourceGroup)
  name: 'public-record-${uniqueString(checkedName)}'
  params: { zoneName: publicZoneName, label: recordLabel, endpoint: frontDoorHostname }
}
