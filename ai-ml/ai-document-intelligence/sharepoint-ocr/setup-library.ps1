[CmdletBinding()]
param(
    [Parameter(Mandatory)][uri]$Site,
    [Parameter(Mandatory)][guid]$Library,
    [Parameter(Mandatory)][guid]$ClientId
)
$ErrorActionPreference = 'Stop'
$connection = Connect-PnPOnline -Url $Site -ClientId $ClientId -Interactive -ReturnConnection
$columns = @(
    @{ Name='OCRStatus'; Label='OCR status'; Type='Text' }
    @{ Name='OCRText'; Label='Recognized text'; Type='Note' }
    @{ Name='OCRMatches'; Label='Detected objects and matching text'; Type='Note' }
    @{ Name='OCRReviewReason'; Label='OCR review reason'; Type='Text' }
    @{ Name='OCRSourceVersion'; Label='OCR source version'; Type='Text' }
)
$existing = @(Get-PnPField -List $Library -Connection $connection)
foreach ($column in $columns) {
    $field = $existing | Where-Object InternalName -eq $column.Name
    if ($field) {
        if ($field.TypeAsString -ne $column.Type) {
            throw "Field $($column.Name) exists with type $($field.TypeAsString). Expected $($column.Type)."
        }
        if ($column.Type -eq 'Note') {
            $schema = [xml](Get-PnPProperty -ClientObject $field -Property SchemaXml -Connection $connection)
            if ($schema.Field.RichText -eq 'TRUE' -or $schema.Field.UnlimitedLengthInDocumentLibrary -ne 'TRUE') {
                throw "Use a plain, unlimited-length $($column.Name) field before enabling the flow."
            }
        }
        continue
    }
    $extra = if ($column.Type -eq 'Note') { " RichText='FALSE' UnlimitedLengthInDocumentLibrary='TRUE' NumLines='8'" } else { '' }
    $xml = "<Field Type='$($column.Type)' Name='$($column.Name)' StaticName='$($column.Name)' DisplayName='$($column.Label)'$extra />"
    Add-PnPFieldFromXml -List $Library -FieldXml $xml -Connection $connection | Out-Null
}
Write-Output "OCR columns verified on library $Library."
