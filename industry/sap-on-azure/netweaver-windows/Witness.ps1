function Get-SapProfileDigest([byte[]]$Content, [string]$Sid) {
    $ids = [regex]::Matches([Text.Encoding]::UTF8.GetString($Content), '(?im)^\s*SAPSYSTEMNAME\s*=\s*([A-Z][A-Z0-9]{2})\s*$')
    if ($ids.Count -ne 1 -or $ids[0].Groups[1].Value -ine $Sid) { throw 'The SAP profile belongs to a different or ambiguous SID.' }
    $hash = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($hash.ComputeHash($Content)).Replace('-','').ToLowerInvariant() } finally { $hash.Dispose() }
}

function Get-SapInstances([string[]]$Listing, $Expected) {
    $rows = @()
    $header = 'hostname, instanceNr, httpPort, httpsPort, startPriority, features, dispstatus'
    $start = [array]::IndexOf(@($Listing | ForEach-Object { $_.Trim() }), $header)
    if ($start -lt 0 -or $start + 1 -ge $Listing.Count) { throw 'SAPControl did not return the instance table.' }
    foreach ($line in $Listing[($start+1)..($Listing.Count-1)]) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $fields = @($line -split ',' | ForEach-Object { $_.Trim() })
        if ($fields.Count -ne 7 -or $fields[1] -notmatch '^\d{1,2}$') { throw 'Malformed SAP instance row.' }
        $rows += [pscustomobject]@{ host=$fields[0]; number=('{0:d2}' -f [int]$fields[1]); features=@($fields[5] -split '\|'); status=$fields[6] }
    }
    foreach ($expectedRow in $Expected) {
        $found = @($rows | Where-Object {
            ($_.host -split '\.')[0] -ieq ($expectedRow.hostname -split '\.')[0] -and
            $_.number -ceq $expectedRow.number -and $_.features -contains $expectedRow.feature -and $_.status -eq 'GREEN'
        })
        if ($found.Count -ne 1) { throw "Expected one healthy $($expectedRow.feature) at $($expectedRow.hostname) / $($expectedRow.number)." }
        [pscustomobject]@{ host=$found[0].host.ToLowerInvariant(); number=$found[0].number; feature=$expectedRow.feature }
    }
}
