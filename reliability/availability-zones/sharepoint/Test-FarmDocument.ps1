[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Capture','Verify')][string]$Action,
    [Parameter(Mandatory)][uri]$Site,
    [Parameter(Mandatory)][ValidatePattern('^/[a-zA-Z0-9/ _-]+$')][string]$Library,
    [Parameter(Mandatory)][guid]$RunId,
    [Parameter(Mandatory)][string]$Witness,
    [Parameter(Mandatory)][string]$Receipt
)
$ErrorActionPreference = 'Stop'
if ($Site.UserInfo -or $Site.Query -or $Site.Fragment -or ($Site.Scheme -ne 'https' -and !($Site.Scheme -eq 'http' -and $Site.Host -eq '127.0.0.1'))) {
    throw 'Use a trusted HTTPS site. Loopback HTTP is reserved for the offline fixture.'
}
$base = $Site.AbsoluteUri.TrimEnd('/')
$observed = Get-Content -LiteralPath $Witness -Raw | ConvertFrom-Json
if ($observed.site -ine $base -or !$observed.sql_primary -or !$observed.farm_id -or !$observed.database_group_id -or !$observed.database -or !$observed.sql_listener) {
    throw 'Supply the SharePoint and SQL witness for this site.'
}
$name = "ha-pilot-$RunId.bin"
$relative = "$($Library.TrimEnd('/'))/$name"
$payload = [Text.Encoding]::UTF8.GetBytes("SharePoint HA document $RunId")
$sha = [Security.Cryptography.SHA256]::Create()
try { $expected = [BitConverter]::ToString($sha.ComputeHash($payload)).Replace('-','').ToLowerInvariant() } finally { $sha.Dispose() }
$opts = @{ MaximumRedirection=0; ErrorAction='Stop'; Headers=@{ Accept='application/json;odata=verbose' } }
if ($Site.Scheme -eq 'https') { $opts.UseDefaultCredentials = $true }
$source = "$base/_api/web/GetFileByServerRelativeUrl('$relative')"
if ($Action -eq 'Capture') {
    if (Test-Path -LiteralPath $Receipt) { throw 'Capture requires a new receipt file.' }
    $digest = (Invoke-RestMethod @opts -Method Post -Uri "$base/_api/contextinfo").d.GetContextWebInformation.FormDigestValue
    if (!$digest) { throw 'SharePoint returned no request digest.' }
    $upload = $opts.Clone()
    $upload.Headers = @{ Accept='application/json;odata=verbose'; 'X-RequestDigest'=$digest }
    Invoke-RestMethod @upload -Method Post -ContentType 'application/octet-stream' -Body $payload -Uri "$base/_api/web/GetFolderByServerRelativeUrl('$Library')/Files/add(url='$name',overwrite=false)" | Out-Null
} else {
    $prior = Get-Content -LiteralPath $Receipt -Raw | ConvertFrom-Json
    if ($prior.run_id -ne $RunId.ToString() -or $prior.relative_url -cne $relative -or $prior.sha256 -cne $expected) { throw 'Use the same run, library and captured bytes.' }
    foreach ($key in @('site','farm_id','sql_listener','database','database_group_id')) {
        if ($prior.witness.$key -ine $observed.$key) { throw "Unexpected witness change in $key." }
    }
    if ($prior.witness.sql_primary -ieq $observed.sql_primary) { throw 'SQL primary must have changed since capture.' }
}
$metadata = (Invoke-RestMethod @opts -Uri ($source + '?$select=UniqueId,ServerRelativeUrl')).d
if ([guid]::Empty -eq [guid]$metadata.UniqueId -or $metadata.ServerRelativeUrl -cne $relative) { throw 'Unexpected SharePoint file identity.' }
$tmp = [IO.Path]::GetTempFileName()
try {
    Invoke-WebRequest @opts -UseBasicParsing -Uri ($source + '/$value') -OutFile $tmp
    $hash = (Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($hash -cne $expected -or ($Action -eq 'Verify' -and $prior.unique_id -ine $metadata.UniqueId)) { throw 'The document identity or bytes changed.' }
} finally { Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue }
$result = [ordered]@{ run_id=$RunId.ToString(); relative_url=$relative; unique_id=$metadata.UniqueId; sha256=$hash; witness=$observed }
if ($Action -eq 'Capture') {
    $file = [IO.File]::Open($Receipt, [IO.FileMode]::CreateNew)
    try {
        $writer = New-Object IO.StreamWriter($file)
        try { $writer.WriteLine(($result | ConvertTo-Json -Depth 6)) } finally { $writer.Dispose() }
    } finally { $file.Dispose() }
} else {
    $result | ConvertTo-Json -Depth 6
}
