[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Server,
    [Parameter(Mandatory)][string]$OutputFile,
    [PSCredential]$SqlCredential,
    [switch]$TrustTestCertificate
)
$ErrorActionPreference = 'Stop'
$settings = [Data.SqlClient.SqlConnectionStringBuilder]::new()
$settings['Data Source'] = $Server
$settings['Initial Catalog'] = 'master'
$settings['Connect Timeout'] = 12
$settings['Encrypt'] = $true
$settings['TrustServerCertificate'] = [bool]$TrustTestCertificate
$settings['Integrated Security'] = $null -eq $SqlCredential
$conn = [Data.SqlClient.SqlConnection]::new($settings.ConnectionString)
if ($SqlCredential) {
    $secure = $SqlCredential.Password.Copy()
    $secure.MakeReadOnly()
    $conn.Credential = [Data.SqlClient.SqlCredential]::new($SqlCredential.UserName, $secure)
}
try {
    $conn.Open()
    $command = $conn.CreateCommand()
    $command.CommandText = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'inventory.sql') -Raw
    $row = $command.ExecuteReader()
    if (-not $row.Read()) { throw 'SQL Server returned no inventory row.' }
    $witness = [ordered]@{observedUtc=[DateTimeOffset]::UtcNow.ToString('o')}
    foreach ($column in 'machineName','instanceName','productVersion','edition') { $witness[$column] = [string]$row[$column] }
    $witness | ConvertTo-Json | Set-Content -LiteralPath $OutputFile -Encoding utf8
    Write-Output ("Read {0}\{1} running SQL Server {2}." -f $witness.machineName,$witness.instanceName,$witness.productVersion)
} finally {
    $conn.Dispose()
    if ($secure) { $secure.Dispose() }
}
