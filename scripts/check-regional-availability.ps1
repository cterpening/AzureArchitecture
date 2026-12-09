# Check Regional Availability for Azure Resources
# This script verifies if all resources in a Terraform project can be deployed in specific region(s)

param(
    [Parameter(Mandatory=$true)]
    [string]$TerraformPath,
    
    [Parameter(Mandatory=$false)]
    [string[]]$Regions = @("eastus"),
    
    [Parameter(Mandatory=$false)]
    [string]$RegionGroup,
    
    [Parameter(Mandatory=$false)]
    [string]$SubscriptionId,
    
    [Parameter(Mandatory=$false)]
    [switch]$CompareRegions,
    
    [Parameter(Mandatory=$false)]
    [switch]$ShowBestRegion,
    
    [Parameter(Mandatory=$false)]
    [switch]$ListRegionGroups
)

# Define region groups
$RegionGroups = @{
    "USA" = @(
        "eastus", "eastus2", "centralus", "northcentralus", "southcentralus",
        "westcentralus", "westus", "westus2", "westus3"
    )
    "Europe" = @(
        "northeurope", "westeurope", "uksouth", "ukwest", "francecentral",
        "francesouth", "germanywestcentral", "norwayeast", "switzerlandnorth",
        "swedencentral"
    )
    "Asia" = @(
        "eastasia", "southeastasia", "japaneast", "japanwest", "koreacentral",
        "koreasouth", "centralindia", "southindia", "westindia"
    )
    "AsiaPacific" = @(
        "australiaeast", "australiasoutheast", "australiacentral",
        "eastasia", "southeastasia", "japaneast", "japanwest",
        "koreacentral", "koreasouth"
    )
    "Americas" = @(
        "eastus", "eastus2", "centralus", "northcentralus", "southcentralus",
        "westcentralus", "westus", "westus2", "westus3",
        "canadacentral", "canadaeast", "brazilsouth", "brazilsoutheast"
    )
    "EMEA" = @(
        "northeurope", "westeurope", "uksouth", "ukwest", "francecentral",
        "francesouth", "germanywestcentral", "norwayeast", "switzerlandnorth",
        "swedencentral", "uaenorth", "southafricanorth"
    )
    "Global" = @(
        "eastus", "eastus2", "westus2", "westeurope", "northeurope",
        "southeastasia", "japaneast", "australiaeast", "uksouth"
    )
    "USPrimary" = @(
        "eastus", "eastus2", "westus2", "centralus"
    )
    "EuropePrimary" = @(
        "westeurope", "northeurope", "uksouth", "francecentral"
    )
    "AsiaPrimary" = @(
        "southeastasia", "eastasia", "japaneast", "australiaeast"
    )
}

# If ListRegionGroups is specified, show available groups and exit
if ($ListRegionGroups) {
    Write-Host "=== Available Region Groups ===" -ForegroundColor Cyan
    Write-Host ""
    foreach ($groupName in $RegionGroups.Keys | Sort-Object) {
        Write-Host "$groupName :" -ForegroundColor Yellow
        $regions = $RegionGroups[$groupName]
        Write-Host "  Regions: $($regions -join ', ')" -ForegroundColor Gray
        Write-Host "  Count: $($regions.Count)" -ForegroundColor Gray
        Write-Host ""
    }
    Write-Host "Usage Examples:" -ForegroundColor Cyan
    Write-Host "  # Check all USA regions" -ForegroundColor Gray
    Write-Host "  .\scripts\check-regional-availability.ps1 -TerraformPath '.\web\basic-web-application\terraform' -RegionGroup 'USA' -CompareRegions" -ForegroundColor Gray
    Write-Host ""
    Write-Host "  # Find best region in Europe" -ForegroundColor Gray
    Write-Host "  .\scripts\check-regional-availability.ps1 -TerraformPath '.\web\basic-web-application\terraform' -RegionGroup 'Europe' -ShowBestRegion" -ForegroundColor Gray
    Write-Host ""
    Write-Host "  # Compare primary regions globally" -ForegroundColor Gray
    Write-Host "  .\scripts\check-regional-availability.ps1 -TerraformPath '.\web\basic-web-application\terraform' -RegionGroup 'Global' -CompareRegions" -ForegroundColor Gray
    exit 0
}

# If RegionGroup is specified, use those regions
if ($RegionGroup) {
    if ($RegionGroups.ContainsKey($RegionGroup)) {
        $Regions = $RegionGroups[$RegionGroup]
        Write-Host "Using region group: $RegionGroup" -ForegroundColor Cyan
    } else {
        Write-Host "❌ Unknown region group: $RegionGroup" -ForegroundColor Red
        Write-Host ""
        Write-Host "Available groups: $($RegionGroups.Keys -join ', ')" -ForegroundColor Yellow
        Write-Host ""
        Write-Host "Use -ListRegionGroups to see all available groups and their regions" -ForegroundColor Gray
        exit 1
    }
}

Write-Host "=== Azure Regional Availability Checker ===" -ForegroundColor Cyan
Write-Host "Terraform Path: $TerraformPath" -ForegroundColor Yellow
Write-Host "Target Region(s): $($Regions -join ', ')" -ForegroundColor Yellow
if ($CompareRegions) {
    Write-Host "Mode: Compare regions side-by-side" -ForegroundColor Yellow
}
if ($ShowBestRegion) {
    Write-Host "Mode: Find best region with most available resources" -ForegroundColor Yellow
}
Write-Host ""

# Set subscription if provided
if ($SubscriptionId) {
    Write-Host "Setting subscription: $SubscriptionId" -ForegroundColor Gray
    az account set --subscription $SubscriptionId
}

# Get current subscription
$currentSub = az account show --query "{name:name, id:id}" -o json | ConvertFrom-Json
Write-Host "Current Subscription: $($currentSub.name) ($($currentSub.id))" -ForegroundColor Green
Write-Host ""

# Parse Terraform files to find resource types
Write-Host "Scanning Terraform files for resource types..." -ForegroundColor Cyan
$nativeDirectory = Join-Path $TerraformPath 'terraform'
if (Test-Path -LiteralPath (Join-Path $nativeDirectory 'main.tf') -PathType Leaf) {
    $TerraformPath = $nativeDirectory
}
$tfFiles = Get-ChildItem -LiteralPath $TerraformPath -Filter "*.tf" -Recurse

$resourceTypes = @{}
foreach ($file in $tfFiles) {
    $content = Get-Content $file.FullName -Raw
    
    # Match resource blocks: resource "azurerm_xxx" "name"
    $matches = [regex]::Matches($content, 'resource\s+"(azurerm_[^"]+)"\s+"[^"]+"')
    foreach ($match in $matches) {
        $resourceType = $match.Groups[1].Value
        if (-not $resourceTypes.ContainsKey($resourceType)) {
            $resourceTypes[$resourceType] = @()
        }
        $resourceTypes[$resourceType] += $file.Name
    }
}

Write-Host "Found $($resourceTypes.Count) unique Azure resource types" -ForegroundColor Green
Write-Host ""

# Map Terraform resource types to Azure provider namespaces
$resourceMapping = @{
    "azurerm_resource_group" = @{Provider="Microsoft.Resources"; Type="resourceGroups"}
    "azurerm_service_plan" = @{Provider="Microsoft.Web"; Type="serverfarms"}
    "azurerm_app_service_plan" = @{Provider="Microsoft.Web"; Type="serverfarms"}
    "azurerm_linux_web_app" = @{Provider="Microsoft.Web"; Type="sites"}
    "azurerm_windows_web_app" = @{Provider="Microsoft.Web"; Type="sites"}
    "azurerm_linux_web_app_slot" = @{Provider="Microsoft.Web"; Type="sites/slots"; ParentOf="azurerm_linux_web_app"}
    "azurerm_windows_web_app_slot" = @{Provider="Microsoft.Web"; Type="sites/slots"; ParentOf="azurerm_windows_web_app"}
    "azurerm_mssql_server" = @{Provider="Microsoft.Sql"; Type="servers"}
    "azurerm_mssql_database" = @{Provider="Microsoft.Sql"; Type="servers/databases"; ParentOf="azurerm_mssql_server"}
    "azurerm_mssql_firewall_rule" = @{Provider="Microsoft.Sql"; Type="servers/firewallRules"; ParentOf="azurerm_mssql_server"}
    "azurerm_key_vault" = @{Provider="Microsoft.KeyVault"; Type="vaults"}
    "azurerm_key_vault_access_policy" = @{Provider="Microsoft.KeyVault"; Type="vaults/accessPolicies"; ParentOf="azurerm_key_vault"}
    "azurerm_key_vault_secret" = @{Provider="Microsoft.KeyVault"; Type="vaults/secrets"; ParentOf="azurerm_key_vault"}
    "azurerm_key_vault_key" = @{Provider="Microsoft.KeyVault"; Type="vaults/keys"; ParentOf="azurerm_key_vault"}
    "azurerm_log_analytics_workspace" = @{Provider="Microsoft.OperationalInsights"; Type="workspaces"}
    "azurerm_application_insights" = @{Provider="Microsoft.Insights"; Type="components"}
    "azurerm_storage_account" = @{Provider="Microsoft.Storage"; Type="storageAccounts"}
    "azurerm_storage_container" = @{Provider="Microsoft.Storage"; Type="storageAccounts/blobServices/containers"; ParentOf="azurerm_storage_account"}
    "azurerm_storage_blob" = @{Provider="Microsoft.Storage"; Type="storageAccounts/blobServices/containers/blobs"; ParentOf="azurerm_storage_account"}
    "azurerm_virtual_network" = @{Provider="Microsoft.Network"; Type="virtualNetworks"}
    "azurerm_subnet" = @{Provider="Microsoft.Network"; Type="virtualNetworks/subnets"; ParentOf="azurerm_virtual_network"}
    "azurerm_network_security_group" = @{Provider="Microsoft.Network"; Type="networkSecurityGroups"}
    "azurerm_network_security_rule" = @{Provider="Microsoft.Network"; Type="networkSecurityGroups/securityRules"; ParentOf="azurerm_network_security_group"}
    "azurerm_public_ip" = @{Provider="Microsoft.Network"; Type="publicIPAddresses"}
    "azurerm_firewall" = @{Provider="Microsoft.Network"; Type="azureFirewalls"}
    "azurerm_bastion_host" = @{Provider="Microsoft.Network"; Type="bastionHosts"}
    "azurerm_vpn_gateway" = @{Provider="Microsoft.Network"; Type="virtualNetworkGateways"}
    "azurerm_kubernetes_cluster" = @{Provider="Microsoft.ContainerService"; Type="managedClusters"}
    "azurerm_container_registry" = @{Provider="Microsoft.ContainerRegistry"; Type="registries"}
    "azurerm_cosmosdb_account" = @{Provider="Microsoft.DocumentDB"; Type="databaseAccounts"}
    "azurerm_eventhub_namespace" = @{Provider="Microsoft.EventHub"; Type="namespaces"}
    "azurerm_eventhub" = @{Provider="Microsoft.EventHub"; Type="namespaces/eventhubs"; ParentOf="azurerm_eventhub_namespace"}
    "azurerm_servicebus_namespace" = @{Provider="Microsoft.ServiceBus"; Type="namespaces"}
    "azurerm_servicebus_queue" = @{Provider="Microsoft.ServiceBus"; Type="namespaces/queues"; ParentOf="azurerm_servicebus_namespace"}
    "azurerm_servicebus_topic" = @{Provider="Microsoft.ServiceBus"; Type="namespaces/topics"; ParentOf="azurerm_servicebus_namespace"}
    "azurerm_eventgrid_topic" = @{Provider="Microsoft.EventGrid"; Type="topics"}
    "azurerm_logic_app_workflow" = @{Provider="Microsoft.Logic"; Type="workflows"}
    "azurerm_function_app" = @{Provider="Microsoft.Web"; Type="sites"}
    "azurerm_linux_function_app" = @{Provider="Microsoft.Web"; Type="sites"}
    "azurerm_windows_function_app" = @{Provider="Microsoft.Web"; Type="sites"}
    "azurerm_stream_analytics_job" = @{Provider="Microsoft.StreamAnalytics"; Type="streamingjobs"}
    "azurerm_data_lake_store" = @{Provider="Microsoft.DataLakeStore"; Type="accounts"}
    "azurerm_batch_account" = @{Provider="Microsoft.Batch"; Type="batchAccounts"}
    "azurerm_cognitive_account" = @{Provider="Microsoft.CognitiveServices"; Type="accounts"}
}

# Check availability for each resource type across all regions
$allResults = @{}
$regionScores = @{}

foreach ($region in $Regions) {
    $regionScores[$region] = 0
    $allResults[$region] = @()
}

Write-Host "Checking regional availability..." -ForegroundColor Cyan
Write-Host ""

foreach ($tfResourceType in $resourceTypes.Keys | Sort-Object) {
    $mapping = $resourceMapping[$tfResourceType]
    
    if ($null -eq $mapping) {
        if (-not $CompareRegions) {
            Write-Host "⚠️  $tfResourceType - Unknown mapping (manual check required)" -ForegroundColor Yellow
        }
        foreach ($region in $Regions) {
            $allResults[$region] += [PSCustomObject]@{
                TerraformType = $tfResourceType
                Provider = "Unknown"
                Status = "Unknown"
                Region = $region
                Files = ($resourceTypes[$tfResourceType] -join ", ")
            }
        }
        continue
    }
    
    $provider = $mapping.Provider
    $resourceType = $mapping.Type
    
    # Check if this is a child resource (has ParentOf property)
    if ($mapping.ContainsKey("ParentOf")) {
        $parentType = $mapping.ParentOf
        # Child resources are available wherever their parent is available
        # We'll check the parent's availability
        $parentMapping = $resourceMapping[$parentType]
        if ($null -ne $parentMapping) {
            $provider = $parentMapping.Provider
            $resourceType = $parentMapping.Type
        }
    }
    
    # Check if provider is registered
    $providerStatus = az provider show --namespace $provider --query "registrationState" -o tsv 2>$null
    
    if ($providerStatus -ne "Registered") {
        if (-not $CompareRegions) {
            Write-Host "❌ $tfResourceType - Provider $provider not registered" -ForegroundColor Red
        }
        foreach ($region in $Regions) {
            $allResults[$region] += [PSCustomObject]@{
                TerraformType = $tfResourceType
                Provider = $provider
                Status = "Provider Not Registered"
                Region = $region
                Files = ($resourceTypes[$tfResourceType] -join ", ")
            }
        }
        continue
    }
    
    # Get all available locations for this resource type
    $locations = az provider show --namespace $provider --query "resourceTypes[?resourceType=='$resourceType'].locations[]" -o tsv 2>$null
    
    if ($null -eq $locations) {
        if (-not $CompareRegions) {
            Write-Host "⚠️  $tfResourceType - Could not determine availability" -ForegroundColor Yellow
        }
        foreach ($region in $Regions) {
            $allResults[$region] += [PSCustomObject]@{
                TerraformType = $tfResourceType
                Provider = $provider
                Status = "Unknown"
                Region = $region
                Files = ($resourceTypes[$tfResourceType] -join ", ")
            }
        }
        continue
    }
    
    $normalizedLocations = $locations | ForEach-Object { $_ -replace '\s', '' }
    
    # Check each region
    foreach ($region in $Regions) {
        $normalizedRegion = $region -replace '\s', ''
        
        if ($normalizedLocations -contains $normalizedRegion) {
            if (-not $CompareRegions -and $Regions.Count -eq 1) {
                Write-Host "✅ $tfResourceType - Available in $region" -ForegroundColor Green
            }
            $allResults[$region] += [PSCustomObject]@{
                TerraformType = $tfResourceType
                Provider = $provider
                Status = "Available"
                Region = $region
                Files = ($resourceTypes[$tfResourceType] -join ", ")
            }
            $regionScores[$region]++
        } else {
            if (-not $CompareRegions -and $Regions.Count -eq 1) {
                Write-Host "❌ $tfResourceType - NOT available in $region" -ForegroundColor Red
                $availableRegions = ($locations | Select-Object -First 5) -join ", "
                Write-Host "   Available in: $availableRegions..." -ForegroundColor Gray
            }
            $allResults[$region] += [PSCustomObject]@{
                TerraformType = $tfResourceType
                Provider = $provider
                Status = "Not Available"
                Region = $region
                Files = ($resourceTypes[$tfResourceType] -join ", ")
                AvailableRegions = (($locations | Select-Object -First 5) -join ", ")
            }
        }
    }
}

Write-Host ""
Write-Host "=== Summary ===" -ForegroundColor Cyan
Write-Host ""

# Display results based on mode
if ($CompareRegions -and $Regions.Count -gt 1) {
    # Comparison mode - show side-by-side table
    Write-Host "Regional Availability Comparison:" -ForegroundColor Yellow
    Write-Host ""
    
    # Create comparison table
    $comparisonTable = @()
    foreach ($tfResourceType in $resourceTypes.Keys | Sort-Object) {
        $row = [PSCustomObject]@{
            ResourceType = $tfResourceType
        }
        foreach ($region in $Regions) {
            $status = ($allResults[$region] | Where-Object { $_.TerraformType -eq $tfResourceType }).Status
            $symbol = switch ($status) {
                "Available" { "✅" }
                "Not Available" { "❌" }
                "Provider Not Registered" { "⚠️" }
                default { "?" }
            }
            $row | Add-Member -NotePropertyName $region -NotePropertyValue $symbol
        }
        $comparisonTable += $row
    }
    
    $comparisonTable | Format-Table -AutoSize
    
    Write-Host ""
    Write-Host "Region Scores (Available Resources):" -ForegroundColor Yellow
    foreach ($region in $Regions | Sort-Object { $regionScores[$_] } -Descending) {
        $score = $regionScores[$region]
        $total = $resourceTypes.Count
        $percentage = [math]::Round(($score / $total) * 100, 1)
        $color = if ($score -eq $total) { "Green" } elseif ($percentage -ge 80) { "Yellow" } else { "Red" }
        Write-Host "  $region : $score / $total ($percentage%)" -ForegroundColor $color
    }
    
} elseif ($ShowBestRegion) {
    # Find best region mode
    Write-Host "Analyzing best region for deployment..." -ForegroundColor Yellow
    Write-Host ""
    
    $bestRegion = $Regions | Sort-Object { $regionScores[$_] } -Descending | Select-Object -First 1
    $bestScore = $regionScores[$bestRegion]
    $total = $resourceTypes.Count
    
    Write-Host "🏆 Best Region: $bestRegion" -ForegroundColor Green
    Write-Host "   Available Resources: $bestScore / $total" -ForegroundColor Green
    Write-Host ""
    
    # Show unavailable resources in best region
    $unavailable = $allResults[$bestRegion] | Where-Object { $_.Status -ne "Available" }
    if ($unavailable.Count -gt 0) {
        Write-Host "Unavailable in $bestRegion :" -ForegroundColor Yellow
        $unavailable | ForEach-Object {
            Write-Host "  ❌ $($_.TerraformType)" -ForegroundColor Red
            if ($_.AvailableRegions) {
                Write-Host "     Available in: $($_.AvailableRegions)" -ForegroundColor Gray
            }
        }
    }
    
} else {
    # Single region mode - show detailed results
    $region = $Regions[0]
    $results = $allResults[$region]
    $results | Format-Table TerraformType, Provider, Status, Files -AutoSize
}

# Check for SQL Server specific quota issues
if ($resourceTypes.ContainsKey("azurerm_mssql_server")) {
    Write-Host ""
    Write-Host "=== SQL Server Quota Check ===" -ForegroundColor Cyan
    Write-Host ""
    
    foreach ($region in $Regions) {
        $sqlQuota = az sql list-usages --location $region -o json 2>$null | ConvertFrom-Json
        if ($sqlQuota) {
            $serverQuota = $sqlQuota | Where-Object { $_.name -like "*server*" } | Select-Object -First 1
            if ($serverQuota) {
                $used = $serverQuota.currentValue
                $limit = $serverQuota.limit
                $available = $limit - $used
                $percentUsed = if ($limit -gt 0) { [math]::Round(($used / $limit) * 100, 1) } else { 0 }
                
                $statusColor = if ($percentUsed -lt 50) { "Green" } elseif ($percentUsed -lt 80) { "Yellow" } else { "Red" }
                $statusIcon = if ($percentUsed -lt 80) { "✅" } else { "⚠️" }
                
                Write-Host "$statusIcon $region : $used used, $available available (out of $limit total)" -ForegroundColor $statusColor
                
                if ($percentUsed -ge 80) {
                    Write-Host "   ⚠️  Warning: $percentUsed% quota used - consider requesting increase" -ForegroundColor Yellow
                }
            }
        } else {
            Write-Host "⚠️  $region : Could not retrieve quota information" -ForegroundColor Yellow
        }
    }
    
    Write-Host ""
    Write-Host "💡 Quota Explanation:" -ForegroundColor Cyan
    Write-Host "   '0 used, 250 available' = You have plenty of quota (GOOD!)" -ForegroundColor Gray
    Write-Host "   Provisioning errors are usually temporary regional capacity issues, not quota limits." -ForegroundColor Gray
}

# Final recommendations
Write-Host ""
Write-Host "=== Recommendations ===" -ForegroundColor Cyan
Write-Host ""

if ($ShowBestRegion) {
    $bestRegion = $Regions | Sort-Object { $regionScores[$_] } -Descending | Select-Object -First 1
    Write-Host "✅ Deploy to: $bestRegion" -ForegroundColor Green
    Write-Host ""
    Write-Host "Update your terraform.tfvars:" -ForegroundColor Yellow
    Write-Host "  location = `"$bestRegion`"" -ForegroundColor Gray
    exit 0
}

$allAvailable = $true
foreach ($region in $Regions) {
    $unavailable = $allResults[$region] | Where-Object { $_.Status -ne "Available" }
    if ($unavailable.Count -eq 0) {
        Write-Host "✅ All resources available in $region - Ready to deploy!" -ForegroundColor Green
    } else {
        $allAvailable = $false
        Write-Host "❌ $($unavailable.Count) resource(s) unavailable in $region" -ForegroundColor Red
        if ($Regions.Count -eq 1) {
            Write-Host ""
            Write-Host "Try these alternatives:" -ForegroundColor Yellow
            Write-Host "  1. Check other regions:" -ForegroundColor Gray
            Write-Host "     .\scripts\check-regional-availability.ps1 -TerraformPath '$TerraformPath' -Regions @('eastus2','westus2','westeurope') -CompareRegions" -ForegroundColor Gray
            Write-Host ""
            Write-Host "  2. Find best region automatically:" -ForegroundColor Gray
            Write-Host "     .\scripts\check-regional-availability.ps1 -TerraformPath '$TerraformPath' -Regions @('eastus','eastus2','westus2','westeurope','northeurope') -ShowBestRegion" -ForegroundColor Gray
            Write-Host ""
            Write-Host "  3. Request quota increase for restricted resources" -ForegroundColor Gray
        }
    }
}

if ($allAvailable) {
    exit 0
} else {
    exit 1
}

# Made with Bob
