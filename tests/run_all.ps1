# Runs every headless test in tests/ plus the CLAUDE.md main-scene check.
# Usage (from the project root): powershell -ExecutionPolicy Bypass -File tests\run_all.ps1 [-Godot <path>] [-Balance]
param(
    [string]$Godot = "C:\Program Files\Godot\Godot.exe",
    [switch]$Balance
)

$ErrorActionPreference = "Continue"
$project = Split-Path -Parent $PSScriptRoot
$failed = @()

function Invoke-Godot([string[]]$GodotArgs) {
    $output = & $Godot --headless --path $project @GodotArgs 2>&1 | ForEach-Object { "$_" }
    return @{ Code = $LASTEXITCODE; Output = $output }
}

foreach ($test in Get-ChildItem (Join-Path $PSScriptRoot "test_*.gd") | Sort-Object Name) {
    $result = Invoke-Godot @("--script", "res://tests/$($test.Name)")
    $errors = $result.Output | Where-Object { $_ -match "FAIL|SCRIPT ERROR|^ERROR" }
    if ($result.Code -ne 0 -or $errors) {
        $failed += $test.Name
        Write-Host "FAIL  $($test.Name) (exit $($result.Code))" -ForegroundColor Red
        $errors | ForEach-Object { Write-Host "      $_" }
    } else {
        Write-Host "PASS  $($test.Name)" -ForegroundColor Green
    }
}

$main = Invoke-Godot @("--quit-after", "180", "res://scenes/main/main.tscn")
$mainErrors = $main.Output | Where-Object { $_ -match "SCRIPT ERROR|ERROR:" }
if ($main.Code -ne 0 -or $mainErrors) {
    $failed += "main.tscn"
    Write-Host "FAIL  main.tscn headless run (exit $($main.Code))" -ForegroundColor Red
    $mainErrors | ForEach-Object { Write-Host "      $_" }
} else {
    Write-Host "PASS  main.tscn headless run" -ForegroundColor Green
}

if ($Balance) {
    (Invoke-Godot @("--script", "res://tests/combat_balance_report.gd")).Output | Where-Object { $_ -notmatch "^Godot Engine|godot_ai" }
}

if ($failed.Count -gt 0) {
    Write-Host "`n$($failed.Count) failing: $($failed -join ', ')" -ForegroundColor Red
    exit 1
}
Write-Host "`nAll passed." -ForegroundColor Green
exit 0
