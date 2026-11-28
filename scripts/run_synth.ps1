<#
.SYNOPSIS
    Runs Vivado batch ablation synthesis across all 4 RV32I configurations
    targeting Artix-7 (xc7a35tcsg324-1).
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\scripts\run_synth.ps1
#>

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
Push-Location $ProjectRoot

try {
    if (-not (Get-Command vivado -ErrorAction SilentlyContinue)) {
        Write-Error "Vivado CLI tool 'vivado' not found in PATH. Add D:\AMDDesignTools\2026.2\Vivado\bin to User PATH."
        exit 1
    }

    $ReportDir = Join-Path $ProjectRoot "synth\reports"
    if (-not (Test-Path $ReportDir)) {
        New-Item -ItemType Directory -Path $ReportDir | Out-Null
    }

    $LogFile = Join-Path $ReportDir "vivado_synth.log"
    $JouFile = Join-Path $ReportDir "vivado_synth.jou"

    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host " Running Vivado Batch Ablation Synthesis (4 Configurations)" -ForegroundColor Cyan
    Write-Host " Target: xc7a35tcsg324-1 | Clock: 20.000 ns (50 MHz)" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan

    & vivado -mode batch -source synth/run_ablation_synth.tcl -log $LogFile -journal $JouFile
    if ($LASTEXITCODE -ne 0) {
        Write-Host "FAIL: Vivado batch synthesis exited with code $LASTEXITCODE. Check $LogFile" -ForegroundColor Red
        exit $LASTEXITCODE
    }

    $Configs = @("baseline", "power_opt", "fusion_only", "all_combined")
    foreach ($cfg in $Configs) {
        foreach ($suffix in @("utilization", "timing", "power")) {
            $rpt = Join-Path $ReportDir "${cfg}_${suffix}.rpt"
            if (-not (Test-Path $rpt)) {
                Write-Error "Missing expected synthesis report: $rpt"
                exit 1
            }
        }
    }

    Write-Host ">>> ABLATION SYNTHESIS COMPLETE (12 reports generated in synth/reports/) <<<" -ForegroundColor Green
    exit 0
}
finally {
    Pop-Location
}
