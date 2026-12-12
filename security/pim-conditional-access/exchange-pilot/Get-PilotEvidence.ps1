# Verify a live sign-in pair and an independently received pilot message.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][Guid]$TenantId,
    [Parameter(Mandatory)][ValidateSet('desktop','mobile','web')][string]$Client,
    [Parameter(Mandatory)][Guid]$UserId,
    [Parameter(Mandatory)][Guid]$WitnessUserId,
    [Parameter(Mandatory)][Guid]$ClientAppId,
    [Parameter(Mandatory)][Guid]$PolicyId,
    [Parameter(Mandatory)][Guid]$AllowedSignInId,
    [Parameter(Mandatory)][Guid]$DeniedSignInId,
    [Parameter(Mandatory)][Guid]$RunId,
    [Parameter(Mandatory)][string]$MessageId,
    [Parameter(Mandatory)][DateTimeOffset]$Start
)
$ErrorActionPreference = 'Stop'
$now = [DateTimeOffset]::UtcNow
if ((Get-MgContext).TenantId -ne $TenantId.ToString()) { throw 'Incorrect Graph tenant.' }
if ($Start -gt $now -or ($now - $Start).TotalHours -gt 24) { throw 'Use a pilot window within the past day.' }
if ($UserId -eq $WitnessUserId -or $AllowedSignInId -eq $DeniedSignInId) { throw 'The mailbox identities and sign-in events must be distinct.' }
$base = 'https://graph.microsoft.com/v1.0'
function Get-PilotSignIn([Guid]$Id, [string]$Outcome) {
    $event = Invoke-MgGraphRequest -Method GET -Uri "$base/auditLogs/signIns/$Id"
    $when = [DateTimeOffset]::Parse($event.createdDateTime)
    $category = if ($Client -eq 'web') { 'Browser' } else { 'Mobile Apps and Desktop clients' }
    if ($event.id -ne $Id.ToString() -or $event.userId -ne $UserId.ToString() -or
        $event.resourceTenantId -ne $TenantId.ToString() -or $event.appId -ne $ClientAppId.ToString() -or
        $event.resourceId -ne '00000002-0000-0ff1-ce00-000000000000' -or
        $event.clientAppUsed -ne $category -or $when -lt $Start -or $when -gt $now) {
        throw 'The sign-in does not match this Exchange pilot.'
    }
    $os = $event.deviceDetail.operatingSystem
    if (($Client -eq 'mobile' -and $os -notmatch '^(iOS|iPadOS|Android)') -or
        ($Client -eq 'desktop' -and $os -notmatch '^(Windows|Mac)')) { throw 'Unexpected client operating system.' }
    $matched = @($event.appliedConditionalAccessPolicies | Where-Object { $_.id -eq $PolicyId.ToString() -and $_.result -eq $Outcome })
    if ($matched.Count -ne 1 -or $event.conditionalAccessStatus -ne $Outcome) { throw 'Missing enforced policy decision.' }
    if ($Outcome -eq 'success') {
        $mfa = @($event.authenticationDetails | Where-Object { $_.succeeded -eq $true -and $_.authenticationStepRequirement -match 'multi.?factor' })
        if ($null -eq $event.status.errorCode -or $event.status.errorCode -ne 0 -or
            $event.authenticationRequirement -ne 'multiFactorAuthentication' -or -not $mfa.Count) { throw 'Missing successful MFA evidence.' }
        if ($Client -eq 'mobile' -and $event.deviceDetail.isCompliant -ne $true) { throw 'The accepted mobile session must use a compliant device.' }
    } elseif ($event.status.errorCode -notin 53003,500121) { throw 'The negative event must record policy denial or a failed MFA challenge.' }
    return $when
}
$allowed = Get-PilotSignIn $AllowedSignInId 'success'
$denied = Get-PilotSignIn $DeniedSignInId 'failure'
$pilot = Invoke-MgGraphRequest -Method GET -Uri "$base/users/$UserId`?`$select=id,mail,userPrincipalName"
$encoded = [Uri]::EscapeDataString($MessageId)
$message = Invoke-MgGraphRequest -Method GET -Uri "$base/users/$WitnessUserId/messages/$encoded`?`$select=id,subject,sender,internetMessageId,receivedDateTime"
$received = [DateTimeOffset]::Parse($message.receivedDateTime)
if ($pilot.id -ne $UserId.ToString() -or $message.id -cne $MessageId -or
    $message.subject -cne "Exchange pilot $Client $RunId" -or -not $message.internetMessageId -or
    -not $message.sender.emailAddress.address -or $message.sender.emailAddress.address -notin @($pilot.mail,$pilot.userPrincipalName) -or
    $received -lt $allowed -or $received -gt $now) { throw 'The independent mailbox has no matching delivery from this pilot session window.' }
[pscustomobject]@{
    TenantId=$TenantId; Client=$Client; RunId=$RunId; PolicyId=$PolicyId
    Allowed=$AllowedSignInId; Denied=$DeniedSignInId; DeniedAt=$denied
    InternetMessageId=$message.internetMessageId; ReceivedAt=$received
}
