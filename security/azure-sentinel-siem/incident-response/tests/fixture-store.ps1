param([string]$TestIncident,[string]$TestWorkspace,[string]$TestSubject)
. (Join-Path $PSScriptRoot '../Respond-PilotIncident.ps1')
$ErrorActionPreference='Stop'
$containers = ConvertFrom-Json $env:PILOT_TEST_CONTAINERS -AsHashtable
$store = {
    param($method,$container,$key,$document)
    $base,$query = $containers[$container].Split('?',2)
    $params=@{ Uri="$base/${key}?$query"; Method=$method; SkipHttpErrorCheck=$true; Headers=@{'x-ms-version'='2023-11-03'} }
    if($method -eq 'PUT') {
        $params.Headers['x-ms-blob-type']='BlockBlob'
        $params.Headers['If-None-Match']='*'
        $params.ContentType='application/json'
        $params.Body=ConvertTo-Json $document -Compress
    }
    $res=Invoke-WebRequest @params
    if ($method -eq 'PUT' -and $container -eq 'blocks' -and $res.StatusCode -eq 201 -and $env:PILOT_TEST_DROP_ACK -eq '1') {
        throw 'Test lost the successful block acknowledgement.'
    }
    return Convert-PilotBlobResponse $res $method
}
Invoke-PilotIncident $TestIncident $TestWorkspace $TestSubject $store | ConvertTo-Json -Compress
