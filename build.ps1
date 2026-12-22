# Bundles modules/ + DexecHub.lua into a single DexecHub_Standalone.lua for instant local execution
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$hubPath = Join-Path $root "DexecHub.lua"
$outPath = Join-Path $root "DexecHub_Standalone.lua"
$utf8 = [System.Text.UTF8Encoding]::new($false)

$hub = [System.IO.File]::ReadAllText($hubPath, $utf8) -replace "\r\n", "`n"

function Read-Mod($name) {
    $p = Join-Path $root "modules\$name"
    $src = ([System.IO.File]::ReadAllText($p, $utf8) -replace "\r\n", "`n").TrimEnd()
    return ($src -replace '^return\s+', '')
}

$loggerSrc  = Read-Mod "logger.lua"
$bypassSrc  = Read-Mod "bypass.lua"
$uiSrc      = Read-Mod "ui_library.lua"
$dbSrc      = Read-Mod "games_db.lua"
$adaptSrc   = Read-Mod "obsidian_adapter.lua"

# Replace core module loads with inlined IIFEs
$hub = $hub.Replace('local Logger  = loadModule("logger.lua")', "local Logger  = ($loggerSrc)")
$hub = $hub.Replace('local Bypass  = loadModule("bypass.lua")', "local Bypass  = ($bypassSrc)")
$hub = $hub.Replace('local Library = loadModule("ui_library.lua")', "local Library = ($uiSrc)")
$hub = $hub.Replace('local GamesDB = loadModule("games_db.lua")', "local GamesDB = ($dbSrc)")
$hub = $hub.Replace('local ObsidianAdapter = loadModule("obsidian_adapter.lua")', "local ObsidianAdapter = ($adaptSrc)")

$hub = $hub -replace "`n", "`r`n"
[System.IO.File]::WriteAllText($outPath, $hub, $utf8)

$sizeKB = [math]::Round((Get-Item $outPath).Length / 1024, 1)
$lineCount = (Get-Content $outPath -Encoding UTF8 | Measure-Object -Line).Lines
Write-Host "Generated DexecHub_Standalone.lua ($sizeKB KB, $lineCount lines)"
