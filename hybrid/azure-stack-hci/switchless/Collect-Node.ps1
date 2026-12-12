[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $Layout,
    [Parameter(Mandatory)] [string] $OutputPath
)
$ErrorActionPreference = 'Stop'
$plan = Get-Content -LiteralPath $Layout -Raw | ConvertFrom-Json
$node = $env:COMPUTERNAME
if ($node -notin $plan.nodes.name) { throw "This host is absent from the cable schedule." }
$ports = foreach ($alias in (@($plan.storage_adapters) + @($plan.uplink_adapters))) {
    $nic = Get-NetAdapter -Name $alias -Physical -ErrorAction Stop
    $network = Get-NetIPConfiguration -InterfaceIndex $nic.ifIndex
    $record = [ordered]@{
        alias = $alias
        mac = [string]$nic.MacAddress
        model = [string]$nic.InterfaceDescription
        driver = [string]$nic.DriverVersion
        speed_gbps = [math]::Round(([double]$nic.ReceiveLinkSpeed / 1000000000), 3)
        up = $nic.Status -eq 'Up'
        default_gateway = if ($network.IPv4DefaultGateway) { [string]$network.IPv4DefaultGateway.NextHop } else { $null }
    }
    if ($alias -in $plan.storage_adapters) {
        $record.rdma = [bool](Get-NetAdapterRdma -Name $alias).Enabled
        $cables = @($plan.storage_links | Where-Object {
            @($_.ends | Where-Object { $_.node -eq $node -and $_.port -eq $alias }).Count -eq 1
        })
        if ($cables.Count -ne 1) { throw "Expected exactly one direct cable for $node/$alias." }
        $local = @($cables[0].ends | Where-Object node -eq $node)[0]
        $peer = @($cables[0].ends | Where-Object node -ne $node)[0]
        if ($local.ip -notin @($network.IPv4Address.IPAddress)) { throw "The configured IP for $alias differs from the cable schedule." }
        & ping.exe -4 -n 1 -w 2000 -S $local.ip $peer.ip | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "The cabled peer of $node/$alias did not reply to the source-bound IPv4 probe." }
        $neighbor = Get-NetNeighbor -InterfaceIndex $nic.ifIndex -IPAddress $peer.ip
        $record.peer_mac = [string]$neighbor.LinkLayerAddress
    }
    [pscustomobject]$record
}
$hardware = Get-CimInstance -ClassName Win32_ComputerSystem
[ordered]@{ name = $node.ToLowerInvariant(); machine_model = [string]$hardware.Model; ports = @($ports) } |
    ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $OutputPath -Encoding utf8
