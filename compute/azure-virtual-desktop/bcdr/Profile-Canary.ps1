[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Write','Read')][string]$Mode,
    [Parameter(Mandatory)][guid]$RunId,
    [string]$ExpectedDigest,
    [switch]$RequireFsLogix,
    [string]$ProfileRoot = [Environment]::GetFolderPath('UserProfile')
)
$ErrorActionPreference = 'Stop'
if ($RequireFsLogix) {
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $session = Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\FSLogix\Profiles\Sessions\$sid" -ErrorAction Stop
    if ($session.Status -ne 0 -or $session.Error -gt 0) { throw 'The current user does not have a healthy FSLogix profile session.' }
}
$dir = Join-Path $ProfileRoot 'AppData/Roaming/AvdRecoveryDrill'
$file = Join-Path $dir ($RunId.ToString() + '.bin')
if ($Mode -eq 'Write') {
    [IO.Directory]::CreateDirectory($dir) | Out-Null
    if (-not [IO.File]::Exists($file)) {
        $data = [byte[]]::new(256)
        $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
        try { $rng.GetBytes($data) } finally { $rng.Dispose() }
        $stream = [IO.File]::Open($file, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
        try { $stream.Write($data,0,$data.Length); $stream.Flush($true) } finally { $stream.Dispose() }
    }
} elseif (-not $ExpectedDigest) {
    throw 'Provide the digest recorded before sign-out.'
}
$digest = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
if ($ExpectedDigest -and $digest -ne $ExpectedDigest) { throw 'The recovered profile marker differs.' }
[pscustomobject]@{ RunId=$RunId.ToString(); HostName=$env:COMPUTERNAME; Identity=[Environment]::UserName; SHA256=$digest } | ConvertTo-Json -Compress
