# Shared reader for the checked-in catalog's block layout. Deliberately not a
# general YAML parser. Read entry headers and direct keys only; skip prose and
# nested metadata except the source URL and per-variant verification statuses.
function Get-ArchitectureCatalogEntry {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string] $CatalogPath)

    $raw = Get-Content -LiteralPath $CatalogPath -Raw -Encoding utf8 -ErrorAction Stop
    $parts = [regex]::new('(?m)^entries:[ \t]*\r?$').Split($raw, 2)
    if ($parts.Count -ne 2) { throw 'Catalog has no top-level entries block.' }
    $entryBlock = [regex]::new('(?m)^(?=[a-z_][\w-]*:[ \t]*\r?$)').Split($parts[1], 2)[0]
    $rows = [regex]::Matches($entryBlock, '(?ms)^  - id:[ \t]*(?<id>[a-z0-9][a-z0-9-]*)[ \t]*\r?\n(?<body>.*?)(?=^  - |(?![\s\S]))')
    $headers = [regex]::Matches($entryBlock, '(?m)^  - ').Count
    if ($rows.Count -eq 0 -or $rows.Count -ne $headers) {
        throw 'Catalog entries must all have an unquoted lowercase slug ID.'
    }

    $ids = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($row in $rows) {
        $entryId = $row.Groups['id'].Value
        if (-not $ids.Add($entryId)) { throw "Duplicate catalog ID: $entryId" }
        $body = $row.Groups['body'].Value
        $title = [regex]::Match($body, '(?m)^    (?:title|name):[ \t]*(?<value>[^\r\n]+)').Groups['value'].Value.Trim().Trim('"').Trim("'")
        $path = [regex]::Match($body, '(?m)^    path:[ \t]*(?<value>[^\r\n]+)').Groups['value'].Value.Trim().Trim('"').Trim("'")
        if (-not $title -or -not $path) { throw "Catalog entry $entryId needs a title/name and path." }

        $src = [regex]::Match($body, '(?m)^    (?:source|source_url):[ \t]*(?<value>[^\r\n]*)')
        $source = $src.Groups['value'].Value.Trim().Trim('"').Trim("'")
        if ($src.Success -and -not $source) {
            $section = [regex]::Match($body, '(?ms)^    source:[ \t]*\r?\n(?<body>.*?)(?=^    \S|(?![\s\S]))')
            $source = [regex]::Match($section.Groups['body'].Value, '(?m)^      article_url:[ \t]*(?<value>[^\r\n]*)').Groups['value'].Value.Trim().Trim('"').Trim("'")
        }
        if ($source -in @('null', '~')) { $source = '' }
        $verification = @{}
        $section = [regex]::Match($body, '(?ms)^    verification:[ \t]*\r?\n(?<body>.*?)(?=^    \S|(?![\s\S]))')
        foreach ($variant in [regex]::Matches($section.Groups['body'].Value, '(?ms)^      (?<name>(?:avm_)?(?:terraform|bicep)):[ \t]*\r?\n(?<body>.*?)(?=^      \S|(?![\s\S]))')) {
            $status = [regex]::Match($variant.Groups['body'].Value, '(?m)^        status:[ \t]*(?<value>[^\r\n]+)')
            if (-not $status.Success) { throw "Missing verification status in catalog entry $entryId." }
            $verification.Add($variant.Groups['name'].Value, $status.Groups['value'].Value.Trim())
        }
        [PSCustomObject]@{ Id = $entryId; Name = $title; Slug = $path.TrimEnd('/'); Source = $source; Verification = $verification }
    }
}
