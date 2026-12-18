<#
.SYNOPSIS
    Audits the largest folders on disk (read-only).
.DESCRIPTION
    Walks the immediate children of each scan root, measures recursive
    folder size, and prints the biggest offenders. Nothing is deleted.

    Junctions / symlinks / reparse points are skipped so sizes are not
    double-counted and loops are impossible.

    Examples:
      .\Audit-LargeFolders.ps1                                  # default roots
      .\Audit-LargeFolders.ps1 -Path 'C:\Windows\SoftwareDistribution'
      .\Audit-LargeFolders.ps1 -Top 10 -MinMB 500
#>

[CmdletBinding()]
param(
    [string[]]$Path = @(
        'C:\Windows',
        'C:\ProgramData',
        "$env:LOCALAPPDATA",
        "$env:APPDATA"
    ),
    [int]$Top = 25,
    [int]$MinMB = 50
)

$ErrorActionPreference = 'Continue'
$ProgressPreference    = 'SilentlyContinue'

function Format-GB { param([long]$b)
    if ($b -ge 1GB) { return '{0:N2} GB' -f ($b/1GB) }
    if ($b -ge 1MB) { return '{0:N1} MB' -f ($b/1MB) }
    if ($b -ge 1KB) { return '{0:N0} KB' -f ($b/1KB) }
    return "$b B"
}

function Write-Header { param([string]$Text)
    Write-Host ""
    Write-Host ("=" * 65) -ForegroundColor Cyan
    Write-Host "  $Text" -ForegroundColor Cyan
    Write-Host ("=" * 65) -ForegroundColor Cyan
}

function Measure-Dir { param([string]$p)
    $t = 0L
    try {
        foreach ($f in [System.IO.Directory]::EnumerateFiles($p,'*',[System.IO.SearchOption]::AllDirectories)) {
            try { $t += ([System.IO.FileInfo]$f).Length } catch {}
        }
    } catch {}
    return $t
}

# Is this directory item a junction / symlink / reparse point? Skip those.
function Test-IsReparsePoint { param([System.IO.FileSystemInfo]$item)
    try { return [bool]($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) }
    catch { return $false }
}

Write-Header "LARGE FOLDER AUDIT (read-only)"
Write-Host "  Scanning $($Path.Count) root(s). This can take a few minutes on C:\Windows ..." -ForegroundColor Gray
Write-Host ""

$results = [System.Collections.Generic.List[PSCustomObject]]::new()
$skipped = 0

foreach ($root in $Path) {
    if (-not (Test-Path -LiteralPath $root)) { continue }
    $rootNorm = [System.IO.Path]::GetFullPath($root).TrimEnd('\')
    Write-Host "  Scanning $rootNorm ..." -ForegroundColor DarkGray

    # Files sitting directly in the root count toward a '(root files)' bucket
    $rootFileBytes = 0L
    try {
        foreach ($f in [System.IO.Directory]::EnumerateFiles($rootNorm)) {
            try { $rootFileBytes += ([System.IO.FileInfo]$f).Length } catch {}
        }
    } catch {}

    foreach ($child in [System.IO.Directory]::EnumerateDirectories($rootNorm)) {
        try {
            $di = [System.IO.DirectoryInfo]$child
            if (Test-IsReparsePoint $di) { $skipped++; continue }
        } catch { $skipped++; continue }

        $size = Measure-Dir $child
        if ($size -ge ($MinMB * 1MB)) {
            $results.Add([PSCustomObject]@{
                Path  = $child
                Bytes = $size
            })
        }
    }

    if ($rootFileBytes -ge ($MinMB * 1MB)) {
        $results.Add([PSCustomObject]@{
            Path  = "$rootNorm\(files at root)"
            Bytes = $rootFileBytes
        })
    }
}

Write-Host ""
if ($skipped -gt 0) {
    Write-Host "  Skipped $skipped junction(s)/reparse point(s) to avoid double-counting." -ForegroundColor DarkGray
}

$top = $results | Sort-Object Bytes -Descending | Select-Object -First $Top

if (-not $top) {
    Write-Host "  No folders above $MinMB MB found." -ForegroundColor Green
    exit 0
}

Write-Host ("  {0,-12} {1}" -f 'Size', 'Folder') -ForegroundColor Cyan
Write-Host ("  " + "-" * 90) -ForegroundColor DarkGray

foreach ($r in $top) {
    $col = if ($r.Bytes -ge 5GB) { 'Red' } elseif ($r.Bytes -ge 1GB) { 'Yellow' } else { 'White' }
    Write-Host ("  {0,-12} {1}" -f (Format-GB $r.Bytes), $r.Path) -ForegroundColor $col
}

Write-Host ""
Write-Host "  RED = 5 GB+   YELLOW = 1-5 GB" -ForegroundColor DarkGray
Write-Host "  Re-run with -Path '<folder>' to drill into a specific area." -ForegroundColor Cyan
Write-Host ""
