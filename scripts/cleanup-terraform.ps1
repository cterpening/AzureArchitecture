# Reclaim downloaded Terraform packages under the requested directory.
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Position=0)][string]$Path = '.')
$ErrorActionPreference = 'Stop'
$root = (Get-Item -LiteralPath $Path).FullName
if (-not [IO.Directory]::Exists($root)) { throw "Expected a directory: $Path" }
$directories = @(Get-ChildItem -LiteralPath $root -Filter '.terraform' -Directory -Force -Recurse)
foreach ($directory in $directories) {
    if ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
    foreach ($packageType in 'providers', 'modules') {
        $target = Join-Path $directory.FullName $packageType
        if (-not (Test-Path -LiteralPath $target -PathType Container)) { continue }
        $item = Get-Item -LiteralPath $target -Force
        $relative = [IO.Path]::GetRelativePath($root, $item.FullName)
        if ([IO.Path]::IsPathRooted($relative) -or $relative -eq '..' -or
            $relative.StartsWith('..' + [IO.Path]::DirectorySeparatorChar) -or
            $item.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        if ($PSCmdlet.ShouldProcess($item.FullName, 'Remove downloaded Terraform packages')) {
            Remove-Item -LiteralPath $item.FullName -Recurse -Force -ErrorAction Stop
        }
    }
}
