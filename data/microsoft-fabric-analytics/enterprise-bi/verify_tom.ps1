param([Parameter(Mandatory)][string]$AssemblyDirectory)
$ErrorActionPreference = 'Stop'
foreach ($name in @('Microsoft.AnalysisServices.Runtime.Core', 'Microsoft.AnalysisServices.Core', 'Microsoft.AnalysisServices.Tabular.Json', 'Microsoft.AnalysisServices.Tabular')) {
    [Reflection.Assembly]::LoadFrom((Join-Path $AssemblyDirectory "$name.dll")) | Out-Null
}
$json = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'RetailMetrics.SemanticModel/model.bim')
$db = [Microsoft.AnalysisServices.Tabular.JsonSerializer]::DeserializeDatabase($json, $null, [Microsoft.AnalysisServices.CompatibilityMode]::PowerBI)
if ($db.Model.Tables.Count -ne 2 -or $db.Model.Roles.Count -ne 2 -or $db.Model.Relationships.Count -ne 1) {
    throw 'Unexpected tabular star or role metadata.'
}
foreach ($table in $db.Model.Tables) {
    if ($table.Partitions.Count -ne 1 -or $table.Partitions[0].Mode -ne 'DirectLake' -or $table.Partitions[0].Source.SchemaName -ne 'dbo') {
        throw "Unexpected source for $($table.Name)."
    }
}
Write-Output 'Microsoft Tabular Object Model loaded both Direct Lake partitions, both roles and the relationship.'
