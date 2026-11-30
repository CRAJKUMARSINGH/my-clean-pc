<#
.SYNOPSIS
    Generates browser password-import CSVs from a LOCAL credentials file.
.DESCRIPTION
    Reads email/password pairs from CODE JUNCTION\PASSWORDS.txt (or -CredentialsPath),
    expands them across the sites listed in CODE JUNCTION\ADD ATTACHED PASSWORD SETS TO.md,
    and writes chromium.csv / firefox.csv / yandex-lastpass.csv for one-by-one import.

    SECURITY: the credentials file is never committed. This script contains no passwords.
#>
[CmdletBinding()]
param(
    [string]$CredentialsPath = '',
    [string]$OutDir = ''
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($CredentialsPath)) { $CredentialsPath = Join-Path $PSScriptRoot '..\CODE JUNCTION\PASSWORDS.txt' }
if ([string]::IsNullOrWhiteSpace($OutDir)) { $OutDir = Join-Path $env:USERPROFILE 'BrowserPasswordImports' }
$CredentialsPath = [System.IO.Path]::GetFullPath($CredentialsPath)
$OutDir = [System.IO.Path]::GetFullPath($OutDir)
if (-not (Test-Path -LiteralPath $CredentialsPath)) { throw "Credentials file not found: $CredentialsPath" }
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null

$sites = @(
    @{ Name = 'Retool';       Url = 'https://login.retool.com/' },
    @{ Name = 'Devin';        Url = 'https://app.devin.ai/' },
    @{ Name = 'Kiro';         Url = 'https://app.kiro.dev/signin' },
    @{ Name = 'Cursor';       Url = 'https://cursor.com/dashboard' },
    @{ Name = 'Trae';         Url = 'https://www.trae.ai/login' },
    @{ Name = 'Antigravity';  Url = 'https://antigravity.google.com/' },
    @{ Name = 'GitHub';       Url = 'https://github.com/' },
    @{ Name = 'ChatGPT';      Url = 'https://chatgpt.com/auth/login' },
    @{ Name = 'Emergent';     Url = 'https://app.emergent.sh/' },
    @{ Name = 'Replit';       Url = 'https://replit.com/login' },
    @{ Name = 'Lovable';      Url = 'https://lovable.dev/login' },
    @{ Name = 'Bolt';         Url = 'https://bolt.new/' },
    @{ Name = 'Qoder';        Url = 'https://qoder.com/users/sign-in' }
)

$providers = @{
    'gmail.com'      = @{ Name = 'Google Account (Gmail)'; Url = 'https://accounts.google.com/' }
    'aol.com'        = @{ Name = 'AOL Mail';              Url = 'https://login.aol.com/' }
    'hotmail.com'    = @{ Name = 'Microsoft Account (Hotmail)'; Url = 'https://login.live.com/' }
    'outlook.com'    = @{ Name = 'Microsoft Account (Outlook)'; Url = 'https://login.live.com/' }
    'rediffmail.com' = @{ Name = 'Rediffmail';            Url = 'https://mail.rediff.com/cgi-bin/login.cgi' }
    'mailfence.com'  = @{ Name = 'Mailfence';             Url = 'https://mailfence.com/sw?lf=mailfence&type=L' }
    'tutamail.com'   = @{ Name = 'Tuta (Tutamail)';       Url = 'https://app.tuta.com/login' }
    'yahoo.com'      = @{ Name = 'Yahoo Mail';            Url = 'https://login.yahoo.com/' }
    'yandex.com'     = @{ Name = 'Yandex Mail';           Url = 'https://passport.yandex.com/auth?origin=mail' }
    'xmail.ru'       = @{ Name = 'Mail.ru (xmail.ru)';    Url = 'https://e.mail.ru/' }
}

$creds = New-Object System.Collections.Generic.List[object]
$seen = @{}
foreach ($line in Get-Content -LiteralPath $CredentialsPath) {
    $t = ($line -split '\s+' | Where-Object { $_ })
    if ($t.Count -lt 2) { continue }
    $email = $t[0].Trim(); $password = $t[1].Trim()
    if (-not $email -or -not $password) { continue }
    $key = ($email.ToLowerInvariant() + '|' + $password)
    if ($seen.ContainsKey($key)) { continue }
    $seen[$key] = $true
    $creds.Add([pscustomobject]@{ Email = $email; Password = $password })
}
if ($creds.Count -eq 0) { throw 'No credentials parsed.' }

$entries = New-Object System.Collections.Generic.List[object]
foreach ($c in $creds) {
    foreach ($s in $sites) {
        $entries.Add([pscustomobject]@{ Name = $s.Name; Url = $s.Url; Username = $c.Email; Password = $c.Password })
    }
    $domain = ($c.Email -split '@')[-1].ToLowerInvariant()
    if ($providers.ContainsKey($domain)) {
        $p = $providers[$domain]
        $entries.Add([pscustomobject]@{ Name = $p.Name; Url = $p.Url; Username = $c.Email; Password = $c.Password })
    }
}

function Write-CsvLine {
    param([System.IO.StreamWriter]$Writer, [string[]]$Fields)
    $quoted = foreach ($f in $Fields) {
        $v = if ($null -eq $f) { '' } else { [string]$f }
        if ($v -match '[",\r\n]') { '"' + ($v -replace '"', '""') + '"' } else { $v }
    }
    $Writer.WriteLine(($quoted -join ','))
}

$chromiumPath = Join-Path $OutDir 'chromium.csv'
$firefoxPath  = Join-Path $OutDir 'firefox.csv'
$yandexPath   = Join-Path $OutDir 'yandex-lastpass.csv'

$sw = [System.IO.StreamWriter]::new($chromiumPath, $false, [System.Text.UTF8Encoding]::new($false))
try {
    Write-CsvLine $sw @('name','url','username','password','note')
    foreach ($e in $entries) { Write-CsvLine $sw @($e.Name, $e.Url, $e.Username, $e.Password, '') }
} finally { $sw.Close() }

$sw = [System.IO.StreamWriter]::new($firefoxPath, $false, [System.Text.UTF8Encoding]::new($false))
try {
    Write-CsvLine $sw @('url','username','password','httpRealm','formActionOrigin','guid','timeCreated','timeLastUsed','timePasswordChanged')
    foreach ($e in $entries) { Write-CsvLine $sw @($e.Url, $e.Username, $e.Password, '', '', [guid]::NewGuid().ToString(), '', '', '') }
} finally { $sw.Close() }

$sw = [System.IO.StreamWriter]::new($yandexPath, $false, [System.Text.UTF8Encoding]::new($false))
try {
    Write-CsvLine $sw @('url','username','password','totp','extra','name','grouping','fav')
    foreach ($e in $entries) { Write-CsvLine $sw @($e.Url, $e.Username, $e.Password, '', '', $e.Name, 'Imported', '0') }
} finally { $sw.Close() }

@"
Browser password imports generated.
Credentials: $($creds.Count) unique
Entries per browser: $($entries.Count)
Output: $OutDir
Files: chromium.csv, firefox.csv, yandex-lastpass.csv

Import one browser at a time:
- Chromium browsers (Chrome, Edge, Brave, Vivaldi, Opera, Genspark): use chromium.csv
- Firefox: use firefox.csv
- Yandex/LastPass-style import: use yandex-lastpass.csv
"@ | Set-Content -LiteralPath (Join-Path $OutDir 'import-instructions.txt') -Encoding UTF8

Write-Host "Generated $($entries.Count) entries per browser for $($creds.Count) credentials -> $OutDir" -ForegroundColor Green
