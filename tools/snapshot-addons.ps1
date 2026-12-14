<#
.SYNOPSIS
  Copies the other addons in the WoW: Forever AddOns folder into vendor-ref\addons\<date>\ (git-ignored), so their
  code can be read for compatibility (docs/dev/archive/compat-instructions.md, phase K0). Read-only for the game: it only
  copies out. Leaves out our own folders (GuildLedger, AmazingHub*, GLMeterProbe) and Blizzard_*. GLMeterProbe
  left the repository in cleanup C3 step 4; it stays skipped because a copy of it can remain in the AddOns folder.
  Also unpacks any .zip in vendor-ref\addons-zips\ next to the copy (addons downloaded by hand, not installed).
  Then writes docs\dev\compat\COMPAT_CORPUS.md (python tools\compat-scan.py --manifest).
.EXAMPLE
  .\tools\snapshot-addons.ps1
  .\tools\snapshot-addons.ps1 -AddOnsDir "E:\Games\World of Warcraft\_forever_\Interface\AddOns"
#>
param(
    [string]$AddOnsDir = ""
)

$ErrorActionPreference = "Stop"
$repo = Split-Path $PSScriptRoot -Parent

if (-not $AddOnsDir) {   # the same search as tools\install.ps1
    $tail = "World of Warcraft\_forever_\Interface\AddOns"
    $roots = Get-PSDrive -PSProvider FileSystem | ForEach-Object { $_.Root }
    $candidates = foreach ($r in $roots) {
        Join-Path $r $tail
        Join-Path $r "Program Files (x86)\$tail"
        Join-Path $r "Program Files\$tail"
        Join-Path $r "Games\$tail"
    }
    $AddOnsDir = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $AddOnsDir) { Write-Error "WoW: Forever AddOns folder not found; pass -AddOnsDir `"<path>`"" }
}
if (-not (Test-Path $AddOnsDir)) { Write-Error "AddOns folder not found: $AddOnsDir" }

$date = Get-Date -Format "yyyy-MM-dd"
$dest = Join-Path $repo "vendor-ref\addons\$date"
New-Item -ItemType Directory -Force $dest | Out-Null
Write-Host "from: $AddOnsDir"
Write-Host "to:   $dest"

$skip = @("GuildLedger", "GLMeterProbe")
$count = 0
foreach ($dir in Get-ChildItem -Path $AddOnsDir -Directory) {
    $n = $dir.Name
    if ($skip -contains $n -or $n -like "AmazingHub*" -or $n -like "Blizzard_*") { continue }
    if ($dir.LinkType) { Write-Host "skip $n (a link, not a folder)"; continue }
    robocopy $dir.FullName (Join-Path $dest $n) /E /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { Write-Error "copying $n failed (robocopy $LASTEXITCODE)" }
    $count++
}

$zips = Join-Path $repo "vendor-ref\addons-zips"
if (Test-Path $zips) {
    foreach ($z in Get-ChildItem -Path $zips -Filter *.zip) {
        Expand-Archive -Path $z.FullName -DestinationPath $dest -Force
        Write-Host "unpacked $($z.Name)"
    }
}
Write-Host "copied $count addon folders"

python (Join-Path $repo "tools\compat-scan.py") --manifest $dest
