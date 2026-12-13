<#
    Setup-FleetPCs.ps1
    --------------------------------------------------------------------
    Run this from ONE PC to set up MANY Windows PCs on the same network.

    For each target PC it can:
      - install apps (from apps.txt, using winget)
      - remove common bloatware
      - apply a few sensible settings (power plan)
      - kick off Windows Update
      - report back what worked

    It is SAFE BY DEFAULT:
      - shows you the list and asks you to confirm BEFORE doing anything
      - skips PCs that are offline
      - writes a results log you can read afterwards
      - -WhatIfOnly lets you do a dry run that changes nothing

    --------------------------------------------------------------------
    BEFORE YOU START (one-time, on the target PCs)
      PowerShell Remoting (WinRM) must be ON for this to reach them.
      In a domain this is usually enabled by Group Policy. If not, on each
      target (as admin):   Enable-PSRemoting -Force
      You also need an admin account that works on the target PCs.

    HOW TO RUN
      # from a text file of PC names (one per line):
      .\Setup-FleetPCs.ps1 -ComputerListFile .\computers.txt

      # or pull every enabled PC from Active Directory:
      .\Setup-FleetPCs.ps1 -UseAD

      # dry run first (recommended) - shows what WOULD happen:
      .\Setup-FleetPCs.ps1 -UseAD -WhatIfOnly

    For authorised IT use on computers you manage.
    Part of Simon's free IT tools: https://github.com/Simonsk19-maker
    --------------------------------------------------------------------
#>

[CmdletBinding()]
param(
    [string]$ComputerListFile = ".\computers.txt",
    [switch]$UseAD,
    [string]$AppsFile = ".\apps.txt",
    [switch]$SkipApps,
    [switch]$SkipBloatware,
    [switch]$SkipWindowsUpdate,
    [switch]$WhatIfOnly,
    [string]$LogFolder = ".\logs"
)

$ErrorActionPreference = 'Stop'

function Info($t){ Write-Host "  $t" -ForegroundColor Gray }
function Good($t){ Write-Host "  [OK]   $t" -ForegroundColor Green }
function Warn($t){ Write-Host "  [CHECK] $t" -ForegroundColor Yellow }

Write-Host ""
Write-Host "  Fleet PC Setup  -  run from one PC, set up many" -ForegroundColor Cyan
Write-Host "  ------------------------------------------------" -ForegroundColor Cyan

# ---------- 1. Build the target list ----------
$targets = @()
if ($UseAD) {
    Info "Reading enabled computers from Active Directory..."
    Import-Module ActiveDirectory
    $targets = (Get-ADComputer -Filter {Enabled -eq $true}).Name | Sort-Object
} else {
    if (-not (Test-Path $ComputerListFile)) { throw "Computer list not found: $ComputerListFile" }
    $targets = Get-Content $ComputerListFile | Where-Object { $_ -and ($_ -notmatch '^\s*#') } | ForEach-Object { $_.Trim() }
}
$targets = $targets | Where-Object { $_ } | Select-Object -Unique
if (-not $targets) { throw "No target computers found." }

Info "$($targets.Count) computer(s) on the list."

# ---------- 2. Which are online? ----------
Info "Checking which are switched on and reachable..."
$online  = @()
$offline = @()
foreach ($pc in $targets) {
    if (Test-Connection -ComputerName $pc -Count 1 -Quiet -ErrorAction SilentlyContinue) { $online += $pc }
    else { $offline += $pc }
}
Good "$($online.Count) online"
if ($offline) { Warn "$($offline.Count) offline (will be skipped): $($offline -join ', ')" }
if (-not $online) { throw "No target PCs are online." }

# ---------- 3. Load the app list ----------
$apps = @()
if (-not $SkipApps) {
    if (Test-Path $AppsFile) {
        $apps = Get-Content $AppsFile | Where-Object { $_ -and ($_ -notmatch '^\s*#') } | ForEach-Object { $_.Trim() }
        Info "$($apps.Count) app(s) to install (from $AppsFile)."
    } else {
        Warn "No apps file found ($AppsFile) - skipping app installs."
    }
}

# A small, conservative bloatware list (edit to taste). These are consumer extras.
$bloat = @(
    'Microsoft.BingNews','Microsoft.BingWeather','Microsoft.GamingApp',
    'Microsoft.XboxGamingOverlay','Microsoft.ZuneMusic','Microsoft.ZuneVideo',
    'Microsoft.MicrosoftSolitaireCollection','Microsoft.People','Microsoft.WindowsFeedbackHub'
)

# ---------- 4. Confirm ----------
Write-Host ""
Write-Host "  About to work on $($online.Count) PC(s):" -ForegroundColor Yellow
$online | ForEach-Object { Info " - $_" }
Write-Host "    Install apps:      $([bool]($apps.Count) -and -not $SkipApps)"
Write-Host "    Remove bloatware:  $(-not $SkipBloatware)"
Write-Host "    Windows Update:    $(-not $SkipWindowsUpdate)"
Write-Host "    Dry run only:      $WhatIfOnly"
Write-Host ""
if (-not $WhatIfOnly) {
    $go = Read-Host "Proceed? (y/n)"
    if ($go -notmatch '^(y|yes)$') { Warn "Cancelled - nothing was changed."; return }
}

$cred = Get-Credential -Message "Admin account that works on the target PCs"

# ---------- 5. The work that runs ON each PC ----------
$work = {
    param($apps,$bloat,$skipApps,$skipBloat,$skipWU,$whatIf)
    $r = [ordered]@{ PC = $env:COMPUTERNAME; Apps = ''; Bloat = ''; WU = ''; Notes = '' }

    # winget runs in the user's app path; under remoting we resolve it directly.
    $winget = (Resolve-Path "$env:ProgramFiles\WindowsApps\Microsoft.DesktopAppInstaller_*_x64__8wekyb3d8bbwe\winget.exe" -ErrorAction SilentlyContinue | Select-Object -Last 1).Path

    # ---- Apps ----
    if (-not $skipApps -and $apps) {
        if (-not $winget) { $r.Apps = 'winget not found'; }
        else {
            $done = 0
            foreach ($id in $apps) {
                if ($whatIf) { $done++; continue }
                try {
                    & $winget install --id $id --silent --accept-package-agreements --accept-source-agreements --disable-interactivity 2>$null
                    $done++
                } catch { }
            }
            $r.Apps = "$done/$($apps.Count)"
        }
    } else { $r.Apps = 'skipped' }

    # ---- Bloatware ----
    if (-not $skipBloat) {
        $removed = 0
        foreach ($b in $bloat) {
            if ($whatIf) { continue }
            try { Get-AppxPackage -Name $b -AllUsers -ErrorAction SilentlyContinue | Remove-AppxPackage -ErrorAction SilentlyContinue; $removed++ } catch { }
        }
        $r.Bloat = if ($whatIf) { 'would remove' } else { "$removed checked" }
    } else { $r.Bloat = 'skipped' }

    # ---- Power plan (High performance) ----
    try { if (-not $whatIf) { powercfg /setactive SCHEME_MIN 2>$null } } catch { }

    # ---- Windows Update ----
    if (-not $skipWU) {
        if ($whatIf) { $r.WU = 'would start' }
        else {
            try { Start-Process -FilePath "$env:WinDir\System32\UsoClient.exe" -ArgumentList "StartScan" -WindowStyle Hidden; $r.WU = 'scan started' }
            catch { $r.WU = 'could not start' }
        }
    } else { $r.WU = 'skipped' }

    [PSCustomObject]$r
}

# ---------- 6. Run it across the fleet ----------
Write-Host ""
Info "Working across the network (this can take a while)..."
$results = Invoke-Command -ComputerName $online -Credential $cred -ScriptBlock $work `
    -ArgumentList $apps,$bloat,$SkipApps.IsPresent,$SkipBloatware.IsPresent,$SkipWindowsUpdate.IsPresent,$WhatIfOnly.IsPresent `
    -ErrorAction SilentlyContinue |
    Select-Object PC,Apps,Bloat,WU,Notes

# ---------- 7. Report + log ----------
Write-Host ""
Write-Host "  ================  RESULTS  ================" -ForegroundColor Cyan
$results | Sort-Object PC | Format-Table -AutoSize

if (-not (Test-Path $LogFolder)) { New-Item -ItemType Directory -Path $LogFolder | Out-Null }
$logFile = Join-Path $LogFolder ("FleetSetup_{0}.csv" -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
$results | Export-Csv -Path $logFile -NoTypeInformation -Encoding UTF8
Write-Host ""
Good "Results saved to: $logFile"
if ($offline) { Warn "Remember: $($offline.Count) PC(s) were offline and skipped. Run again later to catch them." }
Write-Host ""
