param([Parameter(Mandatory)][string]$Source)
$ErrorActionPreference = 'Stop'
$references = @((Get-ChildItem -LiteralPath (Join-Path $PSHOME 'ref') -Filter '*.dll').FullName) + @((Join-Path $PSHOME 'Newtonsoft.Json.dll'))
Add-Type -TypeDefinition (Get-Content -LiteralPath $Source -Raw) -ReferencedAssemblies $references -IgnoreWarnings -WarningAction SilentlyContinue
[Console]::WriteLine('ready')
while (($line = [Console]::ReadLine()) -ne $null) {
    try { [Console]::WriteLine([PolicyExpressions]::Run($line)) }
    catch { [Console]::WriteLine((@{ failure=$_.Exception.Message } | ConvertTo-Json -Compress)) }
}
