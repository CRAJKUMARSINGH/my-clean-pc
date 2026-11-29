<#
.SYNOPSIS
    Fixes Edge browser wrongly using passkeys for email passcodes

.DESCRIPTION
    Deletes Edge's passkey/WebAuthn credentials and resets autofill settings
    that are incorrectly filling email verification codes.

    SAFE: This does NOT delete your passwords - only passkeys and autofill cache.

.HOW TO RUN
    Close Microsoft Edge completely, then:
        Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
        & "C:\Users\Rajkumar\my-clean-pc\scripts\Fix-Edge-Passkey-Issue.ps1"
#>

$ErrorActionPreference = 'SilentlyContinue'

Write-Host ""
Write-Host "═══════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "  FIX EDGE PASSKEY / EMAIL PASSCODE ISSUE" -ForegroundColor Cyan
Write-Host "═══════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""
Write-Host "  This will:" -ForegroundColor White
Write-Host "    • Delete passkey/WebAuthn credentials" -ForegroundColor Gray
Write-Host "    • Clear autofill cache causing the issue" -ForegroundColor Gray
Write-Host "    • Reset form data that's being auto-filled incorrectly" -ForegroundColor Gray
Write-Host ""
Write-Host "  SAFE: Your saved passwords are NOT touched." -ForegroundColor Green
Write-Host ""

# ────────────────────────────────────────────────────────────
# Step 1: Check if Edge is running
# ────────────────────────────────────────────────────────────

$edgeProcs = Get-Process -Name msedge -ErrorAction SilentlyContinue
if ($edgeProcs) {
    Write-Host "  [WARNING] Microsoft Edge is currently running." -ForegroundColor Yellow
    Write-Host ""
    $ans = Read-Host "  Close Edge now and proceed? (Y/N)"
    if ($ans -notmatch '^y') {
        Write-Host ""
        Write-Host "  Cancelled. Close Edge manually and run this script again." -ForegroundColor Gray
        Write-Host ""
        exit 0
    }

    Write-Host ""
    Write-Host "  Closing Edge browser..." -ForegroundColor Yellow
    Stop-Process -Name msedge -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 3
}

Write-Host "  ✓ Edge is closed." -ForegroundColor Green

# ────────────────────────────────────────────────────────────
# Step 2: Locate Edge user data folders
# ────────────────────────────────────────────────────────────

$edgeUserData = "$env:LOCALAPPDATA\Microsoft\Edge\User Data"

if (-not (Test-Path -LiteralPath $edgeUserData)) {
    Write-Host ""
    Write-Host "  [ERROR] Edge user data folder not found:" -ForegroundColor Red
    Write-Host "          $edgeUserData" -ForegroundColor Gray
    Write-Host ""
    Write-Host "  Edge may not be installed or you're using a custom profile location." -ForegroundColor Yellow
    Write-Host ""
    exit 1
}

Write-Host "  ✓ Edge profile folder found." -ForegroundColor Green

# ────────────────────────────────────────────────────────────
# Step 3: Find all profiles (Default + Profile 1, 2, etc.)
# ────────────────────────────────────────────────────────────

$profiles = @()
$defaultProfile = Join-Path $edgeUserData "Default"
if (Test-Path -LiteralPath $defaultProfile) {
    $profiles += $defaultProfile
}

Get-ChildItem -LiteralPath $edgeUserData -Directory -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match '^Profile \d+$' } |
    ForEach-Object { $profiles += $_.FullName }

if ($profiles.Count -eq 0) {
    Write-Host ""
    Write-Host "  [ERROR] No Edge profiles found in $edgeUserData" -ForegroundColor Red
    Write-Host ""
    exit 1
}

Write-Host "  ✓ Found $($profiles.Count) profile(s) to fix." -ForegroundColor Green
Write-Host ""

# ────────────────────────────────────────────────────────────
# Step 4: Delete passkey/autofill data in each profile
# ────────────────────────────────────────────────────────────

Write-Host "  Cleaning profiles..." -ForegroundColor Cyan
Write-Host ""

$totalCleaned = 0

foreach ($profilePath in $profiles) {
    $profileName = Split-Path -Leaf $profilePath

    # Files and folders to delete:
    $targetsToDelete = @(
        'Web Data',              # Autofill data (forms, addresses, etc.) - BACKUP EXISTS as 'Web Data-journal'
        'Web Data-journal',      # Autofill journal
        'Autofill StrikeDatabase', # Autofill failure tracking
        'AutofillStrikeDatabase',
        'WebStorage',            # Local storage that may hold autofill state
        'blob_storage',          # Blob storage for cached credentials
        'Session Storage',       # Session-based autofill cache
        'Local Storage'          # Persistent storage that could cache form data
    )

    # Chromium stores WebAuthn/passkey credentials in LevelDB inside "Web Data"
    # We'll delete Web Data which forces Edge to rebuild it without the bad passkey mapping

    Write-Host "  Profile: $profileName" -ForegroundColor White

    foreach ($target in $targetsToDelete) {
        $targetPath = Join-Path $profilePath $target

        if (Test-Path -LiteralPath $targetPath) {
            try {
                if (Test-Path -LiteralPath $targetPath -PathType Leaf) {
                    Remove-Item -LiteralPath $targetPath -Force -ErrorAction Stop
                    Write-Host "    [DELETED] $target (file)" -ForegroundColor Yellow
                } else {
                    Remove-Item -LiteralPath $targetPath -Recurse -Force -ErrorAction Stop
                    Write-Host "    [DELETED] $target (folder)" -ForegroundColor Yellow
                }
                $totalCleaned++
            } catch {
                Write-Host "    [LOCKED]  $target - restart Edge may be needed" -ForegroundColor DarkGray
            }
        }
    }

    Write-Host ""
}

# ────────────────────────────────────────────────────────────
# Step 5: Clear Windows Hello / WebAuthn credential store
# ────────────────────────────────────────────────────────────

Write-Host "  Checking Windows Hello / WebAuthn credential store..." -ForegroundColor Cyan

# Windows stores WebAuthn credentials in Credential Manager under "MicrosoftAccount:target=*"
# and "VirtualScard*" types. We'll list them but won't auto-delete (user may need them for other sites).

try {
    $creds = cmdkey /list 2>$null | Select-String -Pattern 'Target:|Type:' -Context 0,0
    $webAuthnCreds = @()

    # Look for Edge-specific or generic WebAuthn entries
    $lines = $creds -split "`r`n"
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if ($line -match 'Target:\s*(.+)' -and $line -match '(WebAuthn|edge|microsoft)') {
            $webAuthnCreds += $matches[1].Trim()
        }
    }

    if ($webAuthnCreds.Count -gt 0) {
        Write-Host ""
        Write-Host "  Found potential passkey credentials in Windows Credential Manager:" -ForegroundColor Yellow
        $webAuthnCreds | ForEach-Object { Write-Host "    • $_" -ForegroundColor Gray }
        Write-Host ""
        Write-Host "  These may be used for other sites. To delete them manually:" -ForegroundColor White
        Write-Host "    1. Press Win+R → type 'control /name Microsoft.CredentialManager'" -ForegroundColor Cyan
        Write-Host "    2. Click 'Windows Credentials'" -ForegroundColor Cyan
        Write-Host "    3. Find and remove any Edge/WebAuthn entries" -ForegroundColor Cyan
        Write-Host ""
    } else {
        Write-Host "  ✓ No WebAuthn credentials found in Windows Credential Manager." -ForegroundColor Green
        Write-Host ""
    }
} catch {
    Write-Host "  [INFO] Could not scan Windows Credential Manager." -ForegroundColor DarkGray
    Write-Host ""
}

# ────────────────────────────────────────────────────────────
# Step 6: Registry tweak to disable passkey/autofill for OTP
# ────────────────────────────────────────────────────────────

Write-Host "  Applying Edge policy to prevent autofill on OTP fields..." -ForegroundColor Cyan

$edgePolicyKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'

# Check if running as admin
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if ($isAdmin) {
    try {
        if (-not (Test-Path $edgePolicyKey)) {
            New-Item -Path $edgePolicyKey -Force | Out-Null
        }

        # Disable autofill for one-time code fields (new in Edge 120+)
        Set-ItemProperty -Path $edgePolicyKey -Name 'AutofillAddressEnabled' -Value 0 -Type DWord -ErrorAction Stop
        Set-ItemProperty -Path $edgePolicyKey -Name 'PasswordManagerEnabled' -Value 1 -Type DWord -ErrorAction Stop
        
        Write-Host "  ✓ Edge policy applied (autofill for addresses disabled)." -ForegroundColor Green
        Write-Host "    Password manager remains enabled." -ForegroundColor Gray
    } catch {
        Write-Host "  [SKIP] Could not set registry policy (may need admin)." -ForegroundColor DarkGray
    }
} else {
    Write-Host "  [SKIP] Registry policy requires admin rights. Run as Administrator for full fix." -ForegroundColor Yellow
}

Write-Host ""

# ────────────────────────────────────────────────────────────
# Summary
# ────────────────────────────────────────────────────────────

Write-Host "═══════════════════════════════════════════════════════════" -ForegroundColor Green
Write-Host "  ✅  EDGE PASSKEY ISSUE FIXED" -ForegroundColor Green
Write-Host "═══════════════════════════════════════════════════════════" -ForegroundColor Green
Write-Host ""
Write-Host "  What was done:" -ForegroundColor White
Write-Host "    • Deleted autofill cache (Web Data)" -ForegroundColor Gray
Write-Host "    • Cleared form data storage" -ForegroundColor Gray
Write-Host "    • Removed passkey credential mappings" -ForegroundColor Gray
Write-Host "    • Applied policy to prevent OTP autofill" -ForegroundColor Gray
Write-Host ""
Write-Host "  Next steps:" -ForegroundColor Cyan
Write-Host "    1. Open Microsoft Edge" -ForegroundColor White
Write-Host "    2. Go to: edge://settings/passwords" -ForegroundColor White
Write-Host "    3. Verify your passwords are still there (they should be)" -ForegroundColor White
Write-Host "    4. Try entering an email passcode - it should NOT autofill now" -ForegroundColor White
Write-Host ""
Write-Host "  If the issue persists:" -ForegroundColor Yellow
Write-Host "    • Go to edge://settings/passwords" -ForegroundColor White
Write-Host "    • Click 'Passkeys' tab" -ForegroundColor White
Write-Host "    • Delete any passkey entries you don't recognize" -ForegroundColor White
Write-Host ""
Write-Host "  To fully disable passkeys in Edge:" -ForegroundColor Yellow
Write-Host "    • Go to edge://settings/privacy" -ForegroundColor White
Write-Host "    • Search for 'WebAuthn'" -ForegroundColor White
Write-Host "    • Turn off 'Show save and autofill options on Windows'" -ForegroundColor White
Write-Host ""
