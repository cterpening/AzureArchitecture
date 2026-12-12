param(
    [string] $IncidentId,
    [string] $WorkspaceId,
    [string] $SubjectId,
    [string] $StorageAccount
)

function Get-ApprovalExpiry($Value) {
    if ($Value -is [datetimeoffset]) { return $Value }
    if ($Value -is [datetime] -and $Value.Kind -ne [DateTimeKind]::Unspecified) { return [DateTimeOffset]$Value }
    if ($Value -is [string] -and $Value -match '(Z|[+-]\d\d:\d\d)$') {
        $parsed = [DateTimeOffset]::MinValue
        if ([DateTimeOffset]::TryParse($Value, [ref]$parsed)) { return $parsed }
    }
    return [DateTimeOffset]::MinValue
}

function Convert-PilotBlobResponse($Response, $Method) {
    $status = [int]$Response.StatusCode
    if ($status -eq 409 -and $Response.Headers['x-ms-error-code'] -contains 'BlobAlreadyExists') { $status=412 }
    $body = if ($Method -eq 'GET' -and $status -eq 200) { $Response.Content | ConvertFrom-Json -AsHashtable }
    return @{Status=$status; Body=$body}
}

function Invoke-PilotIncident {
    param(
        [string] $IncidentId,
        [string] $WorkspaceId,
        [string] $SubjectId,
        [scriptblock] $Store
    )
    $ErrorActionPreference = 'Stop'
    if ($WorkspaceId -notmatch '^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft\.OperationalInsights/workspaces/[^/]+$') {
        throw 'Invalid Sentinel workspace ID.'
    }
    $prefix = "$WorkspaceId/providers/Microsoft.SecurityInsights/incidents/"
    if (-not $IncidentId.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'The incident is outside the assigned workspace.'
    }
    $caseId = [Guid]::ParseExact($IncidentId.Substring($prefix.Length),'D').ToString()
    $subject = [Guid]::ParseExact($SubjectId,'D').ToString()
    $incident = ($prefix + $caseId).ToLowerInvariant()

    function Write-Observation([string] $State) {
        $key = "$caseId/$State.json"
        $row = @{ incidentId=$incident; subjectId=$subject; outcome=$State }
        $result = & $Store 'PUT' 'receipts' $key $row
        if ($result.Status -notin 201,412) { throw "Evidence write failed with HTTP $($result.Status)." }
        return $row
    }

    $decisionKey = "$caseId/decision.json"
    $locked = & $Store 'GET' 'receipts' $decisionKey $null
    if ($locked.Status -eq 200) {
        $decision = $locked.Body.decision
        $expires = $locked.Body.expiresAt
    } elseif ($locked.Status -eq 404) {
        $vote = & $Store 'GET' 'approvals' "$caseId.json" $null
        if ($vote.Status -eq 404) { return Write-Observation 'AwaitingApproval' }
        if ($vote.Status -ne 200) { throw "Approval read failed with HTTP $($vote.Status)." }
        $a = $vote.Body
        if ($a.incidentId -ne $incident -or $a.subjectId -ne $subject -or
            $a.decision -cnotin 'Approve','Deny' -or
            (Get-ApprovalExpiry $a.expiresAt) -le [DateTimeOffset]::UtcNow) {
            return Write-Observation 'InvalidApproval'
        }
        $decision = $a.decision
        $expires = $a.expiresAt
        $capture = & $Store 'PUT' 'receipts' $decisionKey @{incidentId=$incident; subjectId=$subject; decision=$decision; expiresAt=$a.expiresAt}
        if ($capture.Status -eq 412) {
            $winner = & $Store 'GET' 'receipts' $decisionKey $null
            if ($winner.Status -ne 200) { throw 'Cannot recover the concurrent approval decision.' }
            $decision = $winner.Body.decision
            $expires = $winner.Body.expiresAt
        } elseif ($capture.Status -ne 201) { throw "Decision write failed with HTTP $($capture.Status)." }
    } else { throw "Decision read failed with HTTP $($locked.Status)." }
    if ($decision -ceq 'Deny') { return Write-Observation 'Denied' }
    if ($decision -cne 'Approve') { throw 'Invalid persisted approval.' }

    # The decision is immutable. A completed case never re-blocks a user after an operator lifts the block.
    $finished = & $Store 'GET' 'receipts' "$caseId/Applied.json" $null
    if ($finished.Status -eq 200) { return $finished.Body }
    if ($finished.Status -ne 404) { throw "Completion read failed with HTTP $($finished.Status)." }
    if ((Get-ApprovalExpiry $expires) -le [DateTimeOffset]::UtcNow) {
        return Write-Observation 'ExpiredDecision'
    }
    $block = & $Store 'PUT' 'blocks' "$subject/$caseId.json" @{incidentId=$incident; subjectId=$subject}
    if ($block.Status -in 401,403) { return Write-Observation 'ActionDenied' }
    if ($block.Status -eq 412) {
        $existing = & $Store 'GET' 'blocks' "$subject/$caseId.json" $null
        if ($existing.Status -ne 200 -or $existing.Body.subjectId -ne $subject -or $existing.Body.incidentId -ne $incident) {
            throw 'The previously written block could not be verified.'
        }
    } elseif ($block.Status -ne 201) { throw "Block write failed with HTTP $($block.Status)." }
    return Write-Observation 'Applied'
}

function Invoke-PilotBlob([string] $Method,[string] $Container,[string] $Key,[object] $Document) {
    $headers = @{ Authorization="Bearer $accessToken"; 'x-ms-version'='2023-11-03' }
    $request = @{ Method=$Method; Uri="https://$StorageAccount.blob.core.windows.net/$Container/$Key"; Headers=$headers; SkipHttpErrorCheck=$true }
    if ($Method -eq 'PUT') {
        $headers['x-ms-blob-type']='BlockBlob'
        $headers['If-None-Match']='*'
        $request.Body = $Document | ConvertTo-Json -Compress
        $request.ContentType = 'application/json'
    }
    $reply = Invoke-WebRequest @request
    return Convert-PilotBlobResponse $reply $Method
}

if ($MyInvocation.InvocationName -ne '.') {
    $ErrorActionPreference='Stop'
    if ($StorageAccount -cnotmatch '^[a-z0-9]{3,24}$') { throw 'Invalid storage account.' }
    $token = Invoke-RestMethod -Method Get -Uri ($env:IDENTITY_ENDPOINT+'?resource=https%3A%2F%2Fstorage.azure.com%2F') -Headers @{'X-IDENTITY-HEADER'=$env:IDENTITY_HEADER; Metadata='True'}
    $accessToken=$token.access_token
    Invoke-PilotIncident $IncidentId $WorkspaceId $SubjectId ${function:Invoke-PilotBlob} | ConvertTo-Json -Compress
}
