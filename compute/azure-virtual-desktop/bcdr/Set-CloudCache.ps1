[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$DrillJson,
    [Parameter(Mandatory)][ValidateSet('primary','secondary')][string]$Site
)
$ErrorActionPreference = 'Stop'
$plan = Get-Content -LiteralPath $DrillJson -Raw | ConvertFrom-Json
$other = if ($Site -eq 'primary') { 'secondary' } else { 'primary' }
$paths = @($plan.$Site.share, $plan.$other.share)
if ($paths[0] -eq $paths[1] -or @($paths | Where-Object { $_ -notmatch '^\\\\[^\\;,"]+\\[^\\;,"]+$' }).Count) {
    throw 'Specify two separate SMB shares in the deployment output.'
}
$providers = @($paths | ForEach-Object { 'type=smb,connectionString=' + $_ })
if (-not $PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Configure FSLogix Cloud Cache')) {
    [pscustomobject]@{ Site=$Site; CCDLocations=$providers }
    return
}
if (-not (Get-Service frxsvc -ErrorAction SilentlyContinue)) { throw 'Install FSLogix Apps on the session host first.' }
$key = 'HKLM:\SOFTWARE\FSLogix\Profiles'
$existing = Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
if ($existing.VHDLocations) { throw 'Migrate the existing VHDLocations configuration to Cloud Cache before continuing.' }
New-Item -Path $key -Force | Out-Null
New-ItemProperty -Path $key -Name CCDLocations -PropertyType MultiString -Value $providers -Force | Out-Null
foreach ($setting in @{Enabled=1; PreventLoginWithFailure=1; PreventLoginWithTempProfile=1; HealthyProvidersRequiredForRegister=1; HealthyProvidersRequiredForUnregister=1}.GetEnumerator()) {
    New-ItemProperty -Path $key -Name $setting.Key -PropertyType DWord -Value $setting.Value -Force | Out-Null
}
New-ItemProperty -Path $key -Name VolumeType -PropertyType String -Value VHDX -Force | Out-Null
Get-ItemProperty -LiteralPath $key | Select-Object Enabled, VolumeType, CCDLocations, HealthyProvidersRequiredForRegister, HealthyProvidersRequiredForUnregister
