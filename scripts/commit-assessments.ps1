#!/usr/bin/env pwsh
# commit-assessments.ps1
# Stage, commit, and push each untracked assessment directory individually.
# Pattern numbers start at $StartNumber.

param(
    [int]$StartNumber = 277
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Collect all untracked assessment directories (sorted)
$untracked = git status --short |
    Where-Object { $_ -match '^\?\? ' -and $_ -match '/assessment/' } |
    ForEach-Object { $_.TrimStart('?').Trim().TrimEnd('/') } |
    Sort-Object

Write-Host "Found $($untracked.Count) untracked assessment directories."

$num = $StartNumber
$total = $untracked.Count
$i = 0

foreach ($path in $untracked) {
    $i++
    $assessmentMd = "$path/CAF_ASSESSMENT.md"

    # Extract title from first line: "# CAF Assessment — <Title>"
    $firstLine = Get-Content $assessmentMd -TotalCount 1 -ErrorAction SilentlyContinue
    if ($firstLine -match '# CAF Assessment\s+[—–-]+\s+(.+)') {
        $title = $Matches[1].Trim()
    } else {
        # Fallback: derive from folder name
        $folderName = Split-Path (Split-Path $path -Parent) -Leaf
        $title = (Get-Culture).TextInfo.ToTitleCase($folderName -replace '-', ' ')
    }

    # Parent pattern path (e.g. "ai-ml/ai-content-safety")
    $patternPath = Split-Path $path -Parent

    $commitMsg = "feat: CAF assessment #$num — $title ($patternPath)"

    Write-Host "[$i/$total] #$num  $patternPath"

    git add "$path/"
    git commit -m $commitMsg
    git push origin main

    $num++
}

Write-Host ""
Write-Host "Done. Committed and pushed $total assessments (#$StartNumber – #$($num-1))."
