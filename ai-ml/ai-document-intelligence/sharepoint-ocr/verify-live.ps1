[CmdletBinding()]
param(
    [Parameter(Mandatory)][uri]$Site,
    [Parameter(Mandatory)][guid]$Library,
    [Parameter(Mandatory)][guid]$ClientId,
    [Parameter(Mandatory)][string]$ReadableImage,
    [Parameter(Mandatory)][string]$BlankImage,
    [Parameter(Mandatory)][string]$ExpectedText,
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
    Write-Output "$status [$($item['OCRSourceVersion'])] $($target.url)"
}
