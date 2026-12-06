<#
.SYNOPSIS
    Runs Vivado post-route out-of-context implementation and SAIF-annotated
    power analysis across all 4 FuseRV configurations targeting Artix-7 (xc7a35tcsg324-1).
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\scripts\run_impl.ps1
#>

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
Push-Location $ProjectRoot

try {
    if (-not (Get-Command vivado -ErrorAction SilentlyContinue)) {
        Write-Error "Vivado CLI tool 'vivado' not found in PATH."
        exit 1
    }

    $Configs    = @("baseline", "power_opt", "fusion_only", "all_combined")
    $Benchmarks = @("sparse_stream", "crc32", "fusion", "c_ctrl_loop")

    foreach ($cfg in $Configs) {
        foreach ($bench in $Benchmarks) {
            $saif = Join-Path $ProjectRoot "synth\saif\${cfg}_${bench}.saif"
            if (-not (Test-Path $saif) -or ((Get-Item $saif).Length -le 0)) {
                Write-Error "Missing or empty SAIF file: $saif. Run .\scripts\gen_saif.ps1 first."
                exit 1
            }
        }
    }

    $ReportDir = Join-Path $ProjectRoot "synth\reports_impl"
    New-Item -ItemType Directory -Force -Path $ReportDir | Out-Null

    $LogFile = Join-Path $ReportDir "vivado_impl.log"
    $JouFile = Join-Path $ReportDir "vivado_impl.jou"

    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host " Running Vivado Post-Route Ablation Impl + SAIF Power" -ForegroundColor Cyan
    Write-Host " Target: xc7a35tcsg324-1 | OOC | Clock: 20.000 ns (50 MHz)" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan

    & vivado -mode batch -source synth/run_ablation_impl.tcl -log $LogFile -journal $JouFile
    if ($LASTEXITCODE -ne 0) {
        Write-Host "FAIL: Vivado post-route implementation exited with code $LASTEXITCODE. Check $LogFile" -ForegroundColor Red
        exit $LASTEXITCODE
    }

    foreach ($cfg in $Configs) {
        foreach ($suffix in @("utilization", "timing")) {
            $rpt = Join-Path $ReportDir "${cfg}_${suffix}.rpt"
            if (-not (Test-Path $rpt)) {
                Write-Error "Missing expected implementation report: $rpt"
                exit 1
            }
        }
        foreach ($bench in $Benchmarks) {
            $pwr = Join-Path $ReportDir "${cfg}_${bench}_power.rpt"
            if (-not (Test-Path $pwr)) {
                Write-Error "Missing expected SAIF power report: $pwr"
                exit 1
            }
        }
    }

    Write-Host ">>> POST-ROUTE IMPLEMENTATION + 16 SAIF POWER REPORTS COMPLETE (synth/reports_impl/) <<<" -ForegroundColor Green
    exit 0
}
finally {
    Pop-Location
}
