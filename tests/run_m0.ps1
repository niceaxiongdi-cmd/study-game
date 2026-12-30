param(
    [string]$Godot = "$env:USERPROFILE\Desktop\Godot_v4.8-stable_win64_console.exe",
    [switch]$SkipLayout
)

$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) {
    throw "Godot console executable not found: $Godot. Pass -Godot with its actual path."
}
$godotExe = (Resolve-Path -LiteralPath $Godot).Path
$runtime = Join-Path $project '.godot\m0_runtime'
$oldAppData = $env:APPDATA
$oldLocalAppData = $env:LOCALAPPDATA
$oldLocation = Get-Location

function Assert-Exit([string]$step) {
    if ($LASTEXITCODE -ne 0) {
        throw "$step failed with exit code $LASTEXITCODE"
    }
}

try {
    Set-Location -LiteralPath $project
    $env:APPDATA = Join-Path $runtime 'Roaming'
    $env:LOCALAPPDATA = Join-Path $runtime 'Local'
    New-Item -ItemType Directory -Force -Path $env:APPDATA, $env:LOCALAPPDATA | Out-Null
    & $godotExe --version
    Assert-Exit 'Version check'
    python tests/m0_static.py
    Assert-Exit 'Static checks'
    python tools/validate_question_bank.py
    Assert-Exit 'JSON migration checks'
    & $godotExe --headless --path . --editor --import --quit
    Assert-Exit 'Editor import'
    & $godotExe --headless --path . --script res://tests/m1_logic.gd
    Assert-Exit 'M1 logic checks'
    & $godotExe --headless --path . --script res://tests/m2_storage.gd
    Assert-Exit 'M2 learning and save checks'
    & $godotExe --headless --path . --script res://tests/m2_restart.gd -- write
    Assert-Exit 'M2 exit and save'
    & $godotExe --headless --path . --script res://tests/m2_restart.gd -- read
    Assert-Exit 'M2 fresh process resume'
    & $godotExe --headless --path . --script res://tests/m3_logic.gd
    Assert-Exit 'M3 picture and grade settings checks'
    & $godotExe --headless --path . --script res://tests/m3_entry.gd
    Assert-Exit 'M3 typed answer checks'
    & $godotExe --headless --path . --script res://tests/m4_visual.gd
    Assert-Exit 'M4 art and access settings checks'
    & $godotExe --headless --path . --script res://tests/m4_home.gd
    Assert-Exit 'Saved homepage checks'
    & $godotExe --headless --path . --script res://tests/m0_smoke.gd
    Assert-Exit 'Six-grade smoke checks'
    if (-not $SkipLayout) {
        foreach ($size in @('640x360', '1280x720')) {
            $log = Join-Path $project ".godot\m0-layout-$size.log"
            & $godotExe --path . --resolution $size --rendering-method gl_compatibility --log-file $log --script res://tests/m0_layout.gd
            Assert-Exit "Layout $size"
        }
    }
    Write-Output 'Requested M0-M4 development checks passed.'
} finally {
    $env:APPDATA = $oldAppData
    $env:LOCALAPPDATA = $oldLocalAppData
    Set-Location -LiteralPath $oldLocation.Path
}
