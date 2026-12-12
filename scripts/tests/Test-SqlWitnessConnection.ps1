$ErrorActionPreference = 'Stop'
$newConnection = Join-Path $PSScriptRoot '../New-SqlWitnessConnection.ps1'
foreach ($scenario in @(
    @{ listener = 'prd-sql.example'; database = 'PRD' }
    @{ listener = 'sp-sql.example,1433'; database = 'master' }
)) {
    $connection = & $newConnection -Listener $scenario.listener -Database $scenario.database
    try {
        $settings = [System.Data.SqlClient.SqlConnectionStringBuilder]::new($connection.ConnectionString)
        if ($connection.State -ne 'Closed' -or $connection.DataSource -cne $scenario.listener -or
            $connection.Database -cne $scenario.database -or !$settings['Integrated Security'] -or
            !$settings['Encrypt'] -or $settings['TrustServerCertificate'] -or !$settings['MultiSubnetFailover']) {
            throw "Unexpected SQL witness connection settings for $($scenario.database)."
        }
    } finally { $connection.Dispose() }
}
Write-Output 'Constructed encrypted Windows-authenticated SQL connections for SAP and SharePoint.'
