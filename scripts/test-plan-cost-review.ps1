param([string]$Estimator = 'azure-cost-est')

$ErrorActionPreference = 'Stop'
$command = Get-Command -Name $Estimator -CommandType Application -ErrorAction Stop
$sample = Join-Path $PSScriptRoot '../governance/cost-management/examples/change-review'
$scope = '/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-synthetic'
$cases = @(
    @{ Name = 'terraform'; Action = 'terraform'; Subtotal = '1.50'; Total = '1.50' }
    @{ Name = 'what-if'; Action = 'arm-what-if'; Subtotal = '9.75'; Total = $null }
)

foreach ($case in $cases) {
    $plan = Join-Path $sample "$($case.Name).json"
    $estimates = Join-Path $sample "$($case.Name)-estimates.json"
    $output = & $command.Source review-plan $plan --estimates $estimates --scope $scope
    if ($LASTEXITCODE -ne 0) { throw "Plan review failed for $($case.Name)." }
    $result = $output | Out-String | ConvertFrom-Json
    if ($result.source_format -ne $case.Action -or $result.changed_resources -ne 2 -or
        $result.currency -ne 'USD' -or $result.known_monthly_delta -ne $case.Subtotal -or
        $result.total_monthly_delta -ne $case.Total -or $result.requested_scope -ne $scope) {
        throw "Unexpected review for $($case.Name)."
    }
    Write-Output "$($case.Name) passed for $($result.changed_resources) scoped resources."
}
