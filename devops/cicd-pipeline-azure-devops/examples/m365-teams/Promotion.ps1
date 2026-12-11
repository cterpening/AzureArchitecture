Set-StrictMode -Version Latest

function Read-PilotChange {
    param([Parameter(Mandatory)][string] $Path)
    $change = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
    if (($change.PSObject.Properties.Name | Sort-Object) -join ',' -cne 'after,before,identity' -or
        $change.identity -cne 'PilotChat') {
        throw 'Only the existing PilotChat policy is in scope.'
    }
    foreach ($state in @($change.before, $change.after)) {
        if (($state.PSObject.Properties.Name | Sort-Object) -join ',' -cne 'AllowGiphy,AllowStickers' -or
            $state.AllowGiphy -isnot [bool] -or $state.AllowStickers -isnot [bool]) {
            throw 'Both states must contain exactly two Boolean messaging settings.'
        }
    }
    return $change
}

function Test-PilotState {
    param($Actual, $Expected)
    return $Actual.AllowGiphy -is [bool] -and $Actual.AllowStickers -is [bool] -and
        $Actual.AllowGiphy -eq $Expected.AllowGiphy -and $Actual.AllowStickers -eq $Expected.AllowStickers
}

function Invoke-PilotChange {
    param(
        [Parameter(Mandatory)] $Change,
        [Parameter(Mandatory)][ValidateSet('Forward','Rollback')] $Direction,
        [Parameter(Mandatory)][scriptblock] $Read,
        [Parameter(Mandatory)][scriptblock] $Apply
    )
    $from = $Change.before
    $to = $Change.after
    if ($Direction -eq 'Rollback') { $from = $Change.after; $to = $Change.before }
    $actual = & $Read
    if ($actual.Ensure -ne 'Present' -or ($actual.Identity -replace '^Tag:', '') -cne $Change.identity) {
        throw 'The named pilot policy must already exist.'
    }
    if (Test-PilotState $actual $to) { return 'AlreadyConverged' }
    if (-not (Test-PilotState $actual $from)) { throw 'Unexpected tenant drift before deployment.' }
    & $Apply $to
    $after = & $Read
    if ($after.Ensure -ne 'Present' -or ($after.Identity -replace '^Tag:', '') -cne $Change.identity -or
        -not (Test-PilotState $after $to)) { throw 'Post-deployment verification failed.' }
    return 'Applied'
}
