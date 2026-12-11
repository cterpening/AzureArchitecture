param(
    [Parameter(Mandatory)][string]$Account,
    [Parameter(Mandatory)][ipaddress]$ExpectedAddress,
    [Parameter(Mandatory)][guid]$ClientId
)
$ErrorActionPreference = 'Stop'
if ($Account -cnotmatch '^[a-z0-9]{3,24}$') { throw 'Invalid Azure storage account name.' }
$hostName = "$Account.blob.core.windows.net"
$addresses = @([System.Net.Dns]::GetHostAddresses($hostName) | ForEach-Object IPAddressToString | Sort-Object -Unique)
if ($addresses.Count -ne 1 -or $addresses[0] -ne $ExpectedAddress.IPAddressToString) {
    throw "DNS returned $($addresses -join ', ') for $hostName."
}
& az login --identity --client-id $ClientId --allow-no-subscriptions --output none
if ($LASTEXITCODE -ne 0) { throw 'Managed identity authentication failed.' }
& az storage container list --auth-mode login --account-name $Account --num-results 1 --only-show-errors --output none
if ($LASTEXITCODE -ne 0) { throw "Private Blob request failed for $hostName." }
"Verified private DNS and an authenticated Blob read for $hostName at $ExpectedAddress."
