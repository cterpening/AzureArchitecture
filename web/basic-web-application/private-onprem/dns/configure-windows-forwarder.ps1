[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [System.Net.IPAddress] $ResolverIp,
    [string] $DnsServer = $env:COMPUTERNAME
)

$zoneName = 'azurewebsites.net'
if ($ResolverIp.AddressFamily -ne [System.Net.Sockets.AddressFamily]::InterNetwork) {
    throw 'Provide the IPv4 address of the hub DNS Private Resolver inbound endpoint.'
}
$zone = Get-DnsServerZone -ComputerName $DnsServer -ErrorAction Stop | Where-Object ZoneName -eq $zoneName
if ($zone -and $zone.ZoneType -ne 'Forwarder') {
    throw "An existing $($zone.ZoneType) zone named $zoneName requires administrator review."
}
if ($zone) {
    $current = Get-DnsServerZone -ComputerName $DnsServer -Name $zoneName -ErrorAction Stop
    if (@($current.MasterServers | ForEach-Object { [string]$_ }) -contains $ResolverIp.IPAddressToString) { return }
    throw "Existing forwarders for $zoneName require DNS administrator review before changing their targets."
}
if ($PSCmdlet.ShouldProcess($DnsServer, "Forward $zoneName queries to $ResolverIp")) {
    Add-DnsServerConditionalForwarderZone -ComputerName $DnsServer -Name $zoneName -MasterServers $ResolverIp -ErrorAction Stop
}
