[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Listener,
    [Parameter(Mandatory)][string]$Database
)

$builder = New-Object System.Data.SqlClient.SqlConnectionStringBuilder
$builder['Data Source'] = $Listener
$builder['Initial Catalog'] = $Database
$builder['Integrated Security'] = $true
$builder['Encrypt'] = $true
$builder['TrustServerCertificate'] = $false
$builder['MultiSubnetFailover'] = $true
[System.Data.SqlClient.SqlConnection]::new($builder.ConnectionString)
