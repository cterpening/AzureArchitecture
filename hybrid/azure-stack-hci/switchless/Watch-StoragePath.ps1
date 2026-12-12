[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $AdapterToDisconnect,
    [Parameter(Mandatory)] [string] $SurvivingAdapter,
    [Parameter(Mandatory)] [ipaddress] $SurvivingPeerIp,
    [Parameter(Mandatory)] [string] $WitnessDirectory,
    [ValidateRange(10, 3600)] [int] $TimeoutSeconds = 120
)
$ErrorActionPreference = 'Stop'
if (-not $WitnessDirectory.StartsWith('\\')) { throw 'Supply a dedicated writable SMB share on the peer node.' }
if ($AdapterToDisconnect -eq $SurvivingAdapter) { throw 'Use two different storage paths to the same node.' }
$server = ($WitnessDirectory.TrimStart('\') -split '\\')[0]
$surviving = Get-NetAdapter -Name $SurvivingAdapter
if ((Get-NetAdapter -Name $AdapterToDisconnect).Status -ne 'Up' -or $surviving.Status -ne 'Up') { throw 'Start the drill with both cabled ports up.' }
$marker = [guid]::NewGuid().ToString('n')
$path = Join-Path $WitnessDirectory "cable-drill-$marker.bin"
$deadline = [datetime]::UtcNow.AddSeconds($TimeoutSeconds)
$last = [datetime]::UtcNow
$maxGap = 0.0
$checks = 0
$downChecks = 0
$recovered = $false
$survivingIp = @(Get-NetIPAddress -InterfaceIndex $surviving.ifIndex -AddressFamily IPv4).IPAddress
try {
    do {
        $bytes = [Text.Encoding]::UTF8.GetBytes("$marker-$checks")
        $stream = [IO.FileStream]::new($path, [IO.FileMode]::Create, [IO.FileAccess]::Write, [IO.FileShare]::Read, 4096, [IO.FileOptions]::WriteThrough)
        try { $stream.Write($bytes, 0, $bytes.Length); $stream.Flush($true) } finally { $stream.Dispose() }
        $value = [IO.File]::ReadAllBytes($path)
        if ([Convert]::ToBase64String($value) -ne [Convert]::ToBase64String($bytes)) { throw 'The new SMB receipt does not match.' }
        $now = [datetime]::UtcNow
        $maxGap = [math]::Max($maxGap, ($now - $last).TotalSeconds)
        $last = $now
        $checks++
        $out = (Get-NetAdapter -Name $AdapterToDisconnect).Status -ne 'Up'
        if ($out) {
            $selected = @(Get-SmbMultichannelConnection -ServerName $server | Where-Object {
                $_.Selected -and $_.ClientRdmaCapable -and $_.ServerRdmaCapable -and
                ([string]$_.ClientIpAddress -in $survivingIp) -and ([string]$_.ServerIpAddress -eq $SurvivingPeerIp.ToString())
            })
            if ((Get-NetAdapter -Name $SurvivingAdapter).Status -ne 'Up' -or $selected.Count -eq 0) {
                throw 'The remaining RDMA-capable SMB path to the selected peer is not active.'
            }
            $downChecks++
        } elseif ($downChecks -gt 0) { $recovered = $true }
        if (-not $recovered) { Start-Sleep -Milliseconds 500 }
    } until ($recovered -or [datetime]::UtcNow -ge $deadline)
    if (-not $recovered) { throw 'The selected cable must be disconnected and restored within the observation window.' }
    [pscustomobject]@{ receipt = $marker; writes_read_back = $checks; writes_while_down = $downChecks; maximum_observed_gap_seconds = $maxGap; recovered = $recovered }
} finally {
    if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path }
}
