<#
.SYNOPSIS
  Deploys (or updates) the guild website on the server: packs web/ and shared/ without settings, databases
  or logs, copies them over SSH and runs web/deploy/setup-web.sh there. The bot is not touched.
.DESCRIPTION
  -FirstTime asks you for the website's settings and writes /etc/guildledger/web.toml on the server:
    * your Discord user id (you become the site's admin)
    * the Discord application's Client ID and Client Secret (Developer Portal > the bot's application > OAuth2)
    * the Blizzard client's ID and Secret (develop.battle.net > API Access; Enter skips it)
    * an invite link to the Discord server for the public page (Enter skips it)
  The secrets are typed here, travel over SSH and are stored only in that file on the server (mode 600).
  They are never written into the repository, and the temporary copy on this PC is deleted at the end.
  Without -FirstTime the server keeps its settings and data: only the code is updated.
  -NoCaddy leaves the server's Caddyfile alone (the script then only prints what to change by hand).
  The server's SSH login comes from bot\config.toml, section [deploy], key ssh (as tools\deploy.ps1), or -Server.
.EXAMPLE
  .\tools\deploy-web.ps1 -FirstTime
  .\tools\deploy-web.ps1
  .\tools\deploy-web.ps1 -DryRun
#>
param(
    [string]$Server = "",                       # default: [deploy] ssh in bot\config.toml
    [string]$Domain = "amazing-forever.com",
    [switch]$FirstTime,                         # ask for the settings and write web.toml on the server
    [switch]$NoCaddy,                           # do not change /etc/caddy/Caddyfile
    [switch]$DryRun                             # only pack and list the files that would be sent
)

$ErrorActionPreference = "Stop"
$tar = Join-Path $env:SystemRoot "System32\tar.exe"   # Windows' own tar (Git's GNU tar misreads C:\ paths)
$root = Split-Path $PSScriptRoot -Parent
$stage = Join-Path $env:TEMP "guildledger-web-deploy"
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
New-Item -ItemType Directory -Force (Join-Path $stage "src") | Out-Null

function Step($msg) { Write-Host "==> $msg" -ForegroundColor Green }
function Plain([Security.SecureString]$s) {
    $p = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
    try { [Runtime.InteropServices.Marshal]::PtrToStringBSTR($p) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($p) }
}
function Toml([string]$s) { ('"' + $s.Replace('\', '\\').Replace('"', '\"') + '"').Replace('$', '$$') }   # $$: a literal $ in -replace

try {
    Step "packing code (no settings, databases, logs, tests)"
    $skipDirs = @("__pycache__", "logs", ".pytest_cache", "build", "tests")
    $keepToml = @("pyproject.toml", "web.example.toml")
    $skipExt = @(".db", ".db-wal", ".db-shm", ".log", ".pyc", ".tmp", ".partial")
    foreach ($top in @("web", "shared")) {
        $base = Join-Path $root $top
        Get-ChildItem -Path $base -Recurse -File | Where-Object {
            $rel = $_.FullName.Substring($root.Length + 1)
            $parts = $rel -split '[\\/]'
            -not ($parts | Where-Object { $skipDirs -contains $_ -or $_ -like "*.egg-info" }) -and
            -not ($_.Extension -eq ".toml" -and -not ($keepToml -contains $_.Name)) -and
            -not ($skipExt -contains $_.Extension)
        } | ForEach-Object {
            $rel = $_.FullName.Substring($root.Length + 1)
            $dest = Join-Path (Join-Path $stage "src") $rel
            New-Item -ItemType Directory -Force (Split-Path $dest -Parent) | Out-Null
            Copy-Item $_.FullName $dest
        }
    }
    $tgz = Join-Path $stage "guildledger-web.tgz"
    & $tar -czf $tgz -C (Join-Path $stage "src") web shared
    if ($LASTEXITCODE -ne 0) { throw "tar failed" }
    if ($DryRun) {
        & $tar -tzf $tgz | Where-Object { $_ -notmatch '/$' }
        Step "dry run: nothing sent"
        return
    }

    $toCopy = @($tgz)
    $setupArgs = " --domain $Domain"
    if (-not $NoCaddy) { $setupArgs += " --caddy" }

    if ($FirstTime) {
        Step "the website's settings (typed here, stored only on the server)"
        $admin = (Read-Host "Your Discord user id (Discord: Settings > Advanced > Developer Mode on, then right-click yourself > Copy User ID)").Trim()
        if ($admin -notmatch '^\d{15,21}$') { throw "a Discord user id is a number with 17 to 19 digits" }
        $dcId = (Read-Host "Discord application: Client ID (Developer Portal > your application > OAuth2)").Trim()
        if ($dcId -notmatch '^\d{15,21}$') { throw "the Client ID is a number with 17 to 19 digits" }
        $dcSecret = (Plain (Read-Host "Discord application: Client Secret (OAuth2 > Reset Secret shows it once; this is not the bot token)" -AsSecureString)).Trim()
        if ($dcSecret.Length -lt 20) { throw "that is too short for a Client Secret" }
        $bzId = (Read-Host "Blizzard client: Client ID (develop.battle.net > API Access; Enter = later)").Trim()
        $bzSecret = ""
        if ($bzId) { $bzSecret = (Plain (Read-Host "Blizzard client: Client Secret" -AsSecureString)).Trim() }
        $invite = (Read-Host "Invite link to the Discord server for the public page (Enter = none)").Trim()
        if ($invite -and $invite -notmatch '^https://discord\.(gg|com)/') { throw "an invite link starts with https://discord.gg/" }

        $example = [IO.File]::ReadAllText((Join-Path $root "web\deploy\web.example.toml"))
        $cfg = $example
        $cfg = $cfg -replace '(?m)^base_url\s*=.*$', ("base_url = " + (Toml "https://$Domain"))
        $cfg = $cfg -replace '(?m)^admins\s*=.*$', "admins = [$admin]"
        $cfg = $cfg -replace '(?ms)(^\[discord\].*?^client_id\s*=\s*)""', ('${1}' + (Toml $dcId))
        $cfg = $cfg -replace '(?ms)(^\[discord\].*?^client_secret\s*=\s*)""', ('${1}' + (Toml $dcSecret))
        $cfg = $cfg -replace '(?ms)(^\[discord\].*?^invite\s*=\s*)""', ('${1}' + (Toml $invite))
        $cfg = $cfg -replace '(?ms)(^\[blizzard\].*?^client_id\s*=\s*)""', ('${1}' + (Toml $bzId))
        $cfg = $cfg -replace '(?ms)(^\[blizzard\].*?^client_secret\s*=\s*)""', ('${1}' + (Toml $bzSecret))
        $import = Join-Path $stage "import"
        New-Item -ItemType Directory -Force $import | Out-Null
        [IO.File]::WriteAllText((Join-Path $import "web.toml"), $cfg.Replace("`r`n", "`n"), (New-Object Text.UTF8Encoding $false))
        $toCopy += (Join-Path $import "web.toml")
        $setupArgs += " --config ~/guildledger-web-deploy/web.toml"
    }

    if (-not $Server) {
        $cfgFile = Join-Path $root "bot\config.toml"
        if (Test-Path $cfgFile) {
            $m = [regex]::Match([IO.File]::ReadAllText($cfgFile), '(?ms)^\[deploy\].*?^\s*ssh\s*=\s*"([^"]+)"')
            if ($m.Success) { $Server = $m.Groups[1].Value }
        }
    }
    if (-not $Server) { throw 'no server: put  [deploy]  ssh = "user@your-server"  into bot\config.toml, or pass -Server' }
    Step "copying to $Server"
    ssh $Server "rm -rf ~/guildledger-web-deploy && mkdir -p ~/guildledger-web-deploy && chmod 700 ~/guildledger-web-deploy"
    if ($LASTEXITCODE -ne 0) { throw "ssh to $Server failed" }
    scp -q @toCopy "${Server}:guildledger-web-deploy/"
    if ($LASTEXITCODE -ne 0) { throw "scp failed" }

    Step "running setup on the server (sudo may ask for your password)"
    $remote = "cd ~/guildledger-web-deploy && mkdir -p src && tar -xzf guildledger-web.tgz -C src && " +
              "sudo bash src/web/deploy/setup-web.sh$setupArgs; rc=`$?; rm -rf ~/guildledger-web-deploy; exit `$rc"
    ssh -t $Server $remote
    if ($LASTEXITCODE -eq 5) {
        Write-Host "==> installed and running, but https://$Domain still shows the old page (see the Caddy lines above)" -ForegroundColor Yellow
        return
    }
    if ($LASTEXITCODE -ne 0) { throw "setup on the server failed (see above)" }
    Step "deployed: https://$Domain"
}
finally {
    if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }  # the staged settings hold two secrets
}
