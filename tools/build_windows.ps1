param(
    [string]$Godot = "$env:USERPROFILE\Desktop\Godot_v4.8-stable_win64_console.exe"
)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) { throw "Godot console executable not found: $Godot" }
$version = (& $Godot --version | Select-Object -First 1).Trim()
if ($version -notmatch '^4\.8\.stable\.official\.') { throw "Expected the tested Godot 4.8 stable, got $version" }
$template = Join-Path $env:APPDATA 'Godot\export_templates\4.8.stable\windows_debug_x86_64.exe'
if (-not (Test-Path -LiteralPath $template -PathType Leaf)) { throw "Missing Godot 4.8 stable Windows x86_64 debug export template: $template. Install matching official export templates in Godot before building." }
$output = Join-Path $project 'build\StarSprout-test.exe'
New-Item -ItemType Directory -Force -Path (Split-Path $output) | Out-Null
# Debug candidate only: permits draft questions. Never claim this as a formal curriculum release.
& $Godot --headless --path $project --export-debug "Windows Desktop" $output
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $output -PathType Leaf)) { throw "Export failed ($LASTEXITCODE)" }
Get-Item -LiteralPath $output
