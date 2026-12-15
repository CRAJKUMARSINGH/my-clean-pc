# New-RCCProject.ps1
# Scaffolds a new RCC building analysis, design, and drafting project.
# Compatible with Windows PowerShell 5.1.
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File scripts\New-RCCProject.ps1 -ProjectName "MyBuilding" -ProjectPath "D:\Projects\RCC"

param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectName,

    [Parameter(Mandatory = $true)]
    [string]$ProjectPath
)

$ErrorActionPreference = "Stop"

# Sanitize project name for folder use
$safeName = ($ProjectName -replace '[^\w\- ]', '' -replace '\s+', '-').Trim('-')
if ([string]::IsNullOrWhiteSpace($safeName)) {
    throw "ProjectName must contain at least one letter or number."
}

$root = Join-Path $ProjectPath $safeName
if (Test-Path $root) {
    Write-Host "Project folder already exists: $root" -ForegroundColor Yellow
    $overwrite = Read-Host "Overwrite? (y/N)"
    if ($overwrite -ne 'y' -and $overwrite -ne 'Y') {
        Write-Host "Aborted." -ForegroundColor Red
        exit 1
    }
    Remove-Item -Path $root -Recurse -Force
}

# Create folder structure
$folders = @(
    "Analysis",
    "Design",
    "Drawings",
    "Calculations",
    "Reports",
    "References",
    "Session-Log"
)

foreach ($folder in $folders) {
    $path = Join-Path $root $folder
    New-Item -ItemType Directory -Path $path -Force | Out-Null
}

# Template files
$templates = @{
    "README.md" = @"
# $ProjectName - RCC Building Project

## Overview
- Project: $ProjectName
- Location: $root
- Created: $(Get-Date -Format "yyyy-MM-dd")

## Workflow
1. Analysis - see Analysis/ANALYSIS-REPORT.md
2. Design - see Design/DESIGN-CALCULATIONS.md
3. Drafting - see Drawings/
4. Review - see Reports/REVIEW-NOTES.md

## Commands
- Scaffold new project: ``powershell -ExecutionPolicy Bypass -File scripts\New-RCCProject.ps1 -ProjectName `"$ProjectName`" -ProjectPath `"$ProjectPath`"``

## Session Log
See Session-Log/SESSION-LOG.md
"@

    "AGENTS.md" = @"
# AGENTS.md - $ProjectName

This project follows the universal agent handbook from the parent repository.
Read the root ``AGENTS.md`` for standards, safety guards, and the RCC workflow.
"@

    "Analysis/ANALYSIS-REPORT.md" = @"
# Analysis Report - $ProjectName

## Inputs
- Architectural drawings:
- Structural drawings:
- Site data:
- Client brief:

## Codes & Standards
- IS 456:
- IS 1893:
- SP 16:
- SP 34:
- Local bye-laws:

## Load Combinations
| Case | DL | LL | WL | EQ | Notes |
|------|----|----|----|----|----|
| 1    |    |    |    |    |      |

## Results
(Add analysis results here.)
"@

    "Design/DESIGN-CALCULATIONS.md" = @"
# Design Calculations - $ProjectName

## Member Schedule
| Member | Size | Reinforcement | Notes |
|--------|------|---------------|-------|
|        |      |               |       |

## Slab Design
(Add slab design here.)

## Beam Design
(Add beam design here.)

## Column Design
(Add column design here.)

## Footing Design
(Add footing design here.)
"@

    "Reports/REVIEW-NOTES.md" = @"
# Review Notes - $ProjectName

## Code Compliance
- [ ] IS 456 checked
- [ ] IS 1893 checked
- [ ] SP 16 checked
- [ ] SP 34 checked

## Deviations & Resolutions
| Item | Deviation | Resolution | Approved By |
|------|-----------|------------|-------------|
|      |           |            |             |

## Sign-off
- Analyst:
- Designer:
- Reviewer:
"@

    "Session-Log/SESSION-LOG.md" = @"
# Session Log - $ProjectName

| Date | Time | Request | Actions | Files Changed | Next Steps |
|------|------|---------|---------|---------------|------------|
| $(Get-Date -Format "yyyy-MM-dd") | $(Get-Date -Format "HH:mm") | Project created | Scaffolded folders and templates | All | Begin Phase 1: Requirements |
"@
}

foreach ($relativePath in $templates.Keys) {
    $fullPath = Join-Path $root $relativePath
    $parent = Split-Path $fullPath -Parent
    if (-not (Test-Path $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    Set-Content -Path $fullPath -Value $templates[$relativePath] -Encoding UTF8
}

Write-Host "RCC project scaffolded at: $root" -ForegroundColor Green
Write-Host "Next step: open $root\README.md and start Phase 1." -ForegroundColor Cyan
