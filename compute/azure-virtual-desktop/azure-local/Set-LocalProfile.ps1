[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)][ValidatePattern('^\\\\[^\\;,"]+\\[^\\;,"]+$')][string]$Share)
$ErrorActionPreference = 'Stop'
if (-not $PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Configure FSLogix VHDX containers at $Share")) {
    [pscustomobject]@{ VHDLocations = $Share; VolumeType = 'VHDX' }
    return
}
$key = 'HKLM:\SOFTWARE\FSLogix\Profiles'
$current = Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
if ($current.CCDLocations -or ($current.VHDLocations -and (@($current.VHDLocations).Count -ne 1 -or $current.VHDLocations -ne $Share))) {
    throw 'A different profile provider is configured. Migrate the existing profiles before enrollment.'
}
New-Item -Path $key -Force | Out-Null
New-ItemProperty $key VHDLocations -PropertyType MultiString -Value @($Share) -Force | Out-Null
New-ItemProperty $key VolumeType -PropertyType String -Value VHDX -Force | Out-Null
foreach ($setting in 'Enabled','PreventLoginWithFailure','PreventLoginWithTempProfile') {
    New-ItemProperty $key $setting -PropertyType DWord -Value 1 -Force | Out-Null
}
