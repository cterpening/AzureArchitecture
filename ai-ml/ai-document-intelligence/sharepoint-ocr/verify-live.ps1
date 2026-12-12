[CmdletBinding()]
param(
    [Parameter(Mandatory)][uri]$Site,
    [Parameter(Mandatory)][guid]$Library,
    [Parameter(Mandatory)][guid]$ClientId,
    [Parameter(Mandatory)][string]$ReadableImage,
    [Parameter(Mandatory)][string]$BlankImage,
    [Parameter(Mandatory)][string]$ExpectedText,
    [string]$ObjectsManifest,
    [ValidateRange(1,120)][int]$TimeoutMinutes = 15
)
$ErrorActionPreference = 'Stop'
$connection = Connect-PnPOnline -Url $Site -ClientId $ClientId -Interactive -ReturnConnection
$list = Get-PnPList -Identity $Library -Includes RootFolder -Connection $connection
$run = [guid]::NewGuid().ToString('N')
$targets = @()
foreach ($case in @(@{ label='readable'; file=$ReadableImage; target='Indexed' }, @{ label='blank'; file=$BlankImage; target='NeedsReview' })) {
    $local = Get-Item -LiteralPath $case.file
    $name = "ocr-$run-$($case.label)$($local.Extension)"
    $uploaded = Add-PnPFile -Path $local.FullName -Folder $list.RootFolder.ServerRelativeUrl -NewFileName $name -Connection $connection
    $targets += @{ url=$uploaded.ServerRelativeUrl; expected=$case.target }
}
$deadline = (Get-Date).AddMinutes($TimeoutMinutes)
foreach ($target in $targets) {
    do {
        $item = Get-PnPFile -Url $target.url -AsListItem -Connection $connection
        $status = [string]$item['OCRStatus']
        if ($status -eq 'Retry') { throw "OCR connector failed for $($target.url). Inspect the flow run." }
        if ($status -eq $target.expected) { break }
        if ((Get-Date) -ge $deadline) { throw "Timed out on $($target.url); last status '$status'." }
        Start-Sleep -Seconds 10
    } while ($true)
    if ($status -eq 'Indexed' -and -not ([string]$item['OCRText']).Contains($ExpectedText)) { throw 'Recognized text did not contain the expected phrase.' }
    if ($status -eq 'NeedsReview' -and (-not $item['OCRReviewReason'] -or $item['OCRText'])) { throw 'The blank file lacks its review evidence.' }
    if ($status -eq 'Indexed' -and $ObjectsManifest) {
        $expected = Get-Content -LiteralPath $ObjectsManifest -Raw | ConvertFrom-Json
        $matches = @(([string]$item['OCRMatches']) | ConvertFrom-Json)
        foreach ($wanted in $expected.matches) {
            $found = @($matches | Where-Object { $_.label -eq $wanted.label -and ([string]$_.text).Contains([string]$wanted.text) })
            if ($found.Count -ne 1) { throw "Expected one object named $($wanted.label) containing $($wanted.text)." }
        }
        foreach ($outside in $expected.exclude) {
            if (([string]$item['OCRText']).Contains([string]$outside)) { throw "Outside text was indexed: $outside" }
        }
    }
    Write-Output "$status [$($item['OCRSourceVersion'])] $($target.url)"
}
