<#
.SYNOPSIS
    Automated Vivado CLI (xvlog / xelab / xsim) simulation runner for RV32I Single-Cycle Core.
.EXAMPLE
    .\scripts\run_sim.ps1 -Top tb_rv32i -Hex programs/fib.hex
    .\scripts\run_sim.ps1 -Top tb_rv32i -Hex programs/sort.hex -SilentStore 1 -NarrowAlu 1 -Fusion 0
#>

param(
    [string]$Top         = "tb_rv32i",
    [string]$TbFile      = "",
    [string]$Hex         = "",
    [int]$SilentStore    = 0,
    [int]$NarrowAlu      = 0,
    [int]$Fusion         = 0,
    [switch]$Clean
)

$ErrorActionPreference = "Stop"

if ($TbFile -eq "") {
    $TbFile = "tb/$Top.sv"
}

# Ensure we run from project root
$ProjectRoot = Split-Path -Parent $PSScriptRoot
Push-Location $ProjectRoot

try {
    $WorkDir = Join-Path $ProjectRoot "sim_work"
    if ($Clean -and (Test-Path $WorkDir)) {
        Remove-Item -Recurse -Force $WorkDir
    }
    if (-not (Test-Path $WorkDir)) {
        New-Item -ItemType Directory -Path $WorkDir | Out-Null
    }

    # Verify Vivado CLI tools are on PATH
    foreach ($tool in @("xvlog", "xelab", "xsim")) {
        if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
            Write-Error "Vivado CLI tool '$tool' not found in PATH. Add D:\AMDDesignTools\2026.2\Vivado\bin to User PATH and restart PowerShell."
            exit 1
        }
    }

    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host " Running Vivado CLI Sim: Top=$Top | SS=$SilentStore NW=$NarrowAlu FUS=$Fusion" -ForegroundColor Cyan
    if ($Hex -ne "") { Write-Host " Program HEX: $Hex" -ForegroundColor Cyan }
    Write-Host "============================================================" -ForegroundColor Cyan

    # 1. Compile RTL + Testbench
    Write-Host "[1/3] Compiling SystemVerilog (xvlog)..." -ForegroundColor Yellow
    $xvlogArgs = @(
        "--sv",
        "--work", "work",
        "-f", "scripts/sim.f"
    )
    if (Test-Path "tb/rv32i_assertions.sv") {
        $xvlogArgs += "tb/rv32i_assertions.sv"
    }
    $xvlogArgs += @(
        $TbFile,
        "--log", "$WorkDir/xvlog.log"
    )
    & xvlog @xvlogArgs
    if ($LASTEXITCODE -ne 0) {
        Write-Host "FAIL: xvlog compilation failed. Check $WorkDir/xvlog.log" -ForegroundColor Red
        exit $LASTEXITCODE
    }

    # 2. Elaborate with Top-Level Optimization Parameters
    Write-Host "[2/3] Elaborating snapshot (xelab)..." -ForegroundColor Yellow
    $HexTag = if ($Hex -ne "") { [System.IO.Path]::GetFileNameWithoutExtension($Hex) } else { "nohex" }
    $SnapName = "snap_${Top}_${HexTag}_SS${SilentStore}_NW${NarrowAlu}_FUS${Fusion}"
    $xelabArgs = @(
        "work.$Top",
        "-debug", "typical",
        "-s", $SnapName,
        "--log", "$WorkDir/xelab.log"
    )
    if ($Top -eq "tb_rv32i") {
        $xelabArgs += @(
            "-generic_top", "`"ENABLE_SILENT_STORE=$SilentStore`"",
            "-generic_top", "`"ENABLE_NARROW_ALU=$NarrowAlu`"",
            "-generic_top", "`"ENABLE_FUSION=$Fusion`""
        )
    }
    & xelab @xelabArgs
    if ($LASTEXITCODE -ne 0) {
        Write-Host "FAIL: xelab elaboration failed. Check $WorkDir/xelab.log" -ForegroundColor Red
        exit $LASTEXITCODE
    }

    # 3. Run Simulation in Batch Mode
    Write-Host "[3/3] Running simulation (xsim)..." -ForegroundColor Yellow
    $WdbFile = Join-Path $WorkDir "${SnapName}.wdb"
    $xsimArgs = @(
        $SnapName,
        "-runall",
        "--wdb", $WdbFile,
        "--log", "$WorkDir/xsim.log"
    )
    if ($Hex -ne "") {
        $FullHex = (Resolve-Path $Hex).Path -replace "\\", "/"
        $xsimArgs += @("-testplusarg", "`"HEX=$FullHex`"")
    }

    $simOutput = & xsim @xsimArgs 2>&1
    $simExit = $LASTEXITCODE
    $simOutput | ForEach-Object { Write-Host $_ }

    if ($simExit -ne 0) {
        Write-Host "FAIL: xsim exited with code $simExit" -ForegroundColor Red
        exit $simExit
    }

    # Strict PASS/FAIL simulation output gate
    $outputText = $simOutput -join "`n"
    if ($outputText -match "FAIL" -or $outputText -match "ERROR") {
        Write-Host ">>> SIMULATION FAILED (Detected FAIL/ERROR in output) <<<" -ForegroundColor Red
        exit 1
    }
    if ($outputText -notmatch "PASS") {
        Write-Host ">>> SIMULATION INCONCLUSIVE (No PASS marker printed) <<<" -ForegroundColor Red
        exit 1
    }

    Write-Host ">>> SIMULATION PASSED <<<" -ForegroundColor Green
    exit 0
}
finally {
    Pop-Location
}
