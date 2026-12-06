<#
.SYNOPSIS
    Generates SAIF switching-activity files across all 4 FuseRV configurations
    and 4 representative workloads into synth/saif/<config>_<bench>.saif.
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\scripts\gen_saif.ps1
#>

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
Push-Location $ProjectRoot

try {
    foreach ($tool in @("xvlog", "xelab", "xsim")) {
        if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
            Write-Error "Vivado CLI tool '$tool' not found in PATH."
            exit 1
        }
    }

    $WorkDir = Join-Path $ProjectRoot "sim_work"
    $SaifDir = Join-Path $ProjectRoot "synth\saif"
    $XsimDir = Join-Path $ProjectRoot "xsim.dir"
    New-Item -ItemType Directory -Force -Path $WorkDir | Out-Null
    New-Item -ItemType Directory -Force -Path $SaifDir | Out-Null

    $Configs = @(
        @{ Name="baseline";     SS=0; NW=0; FUS=0 },
        @{ Name="power_opt";    SS=1; NW=1; FUS=0 },
        @{ Name="fusion_only";  SS=0; NW=0; FUS=1 },
        @{ Name="all_combined"; SS=1; NW=1; FUS=1 }
    )
    $Benchmarks = @("sparse_stream", "crc32", "fusion", "c_ctrl_loop")

    foreach ($cfg in $Configs) {
        if (Test-Path $XsimDir) {
            Remove-Item -Recurse -Force $XsimDir
        }
        $snap = "snap_saif_$($cfg.Name)"

        Write-Host "============================================================" -ForegroundColor Cyan
        Write-Host " SAIF Config: $($cfg.Name) (SS=$($cfg.SS) NW=$($cfg.NW) FUS=$($cfg.FUS))" -ForegroundColor Cyan
        Write-Host "============================================================" -ForegroundColor Cyan

        # Compile with presence-based -d flags (avoid '=' in xvlog.bat args) rather than
        # -generic_top so SAIF hierarchy stays cleanly /tb_rv32i/dut without suffixes.
        $xvlogArgs = @(
            "--sv",
            "--work", "work",
            "-f", "scripts/sim.f",
            "tb/rv32i_assertions.sv",
            "tb/tb_rv32i.sv",
            "--log", "$WorkDir/xvlog_saif_$($cfg.Name).log"
        )
        if ($cfg.SS  -eq 1) { $xvlogArgs += @("-d", "SAIF_ENABLE_SS") }
        if ($cfg.NW  -eq 1) { $xvlogArgs += @("-d", "SAIF_ENABLE_NW") }
        if ($cfg.FUS -eq 1) { $xvlogArgs += @("-d", "SAIF_ENABLE_FUS") }
        & xvlog @xvlogArgs
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

        $xelabArgs = @(
            "work.tb_rv32i",
            "-debug", "all",
            "-s", $snap,
            "--log", "$WorkDir/xelab_saif_$($cfg.Name).log"
        )
        & xelab @xelabArgs
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

        foreach ($bench in $Benchmarks) {
            $hexPath  = (Resolve-Path "programs/${bench}.hex").Path -replace "\\", "/"
            $saifOut  = (Join-Path $SaifDir "$($cfg.Name)_${bench}.saif") -replace "\\", "/"
            $xsimLog  = "$WorkDir/xsim_saif_$($cfg.Name)_${bench}.log"
            $env:SAIF_OUT = $saifOut

            if (Test-Path $saifOut) { Remove-Item -Force $saifOut }

            $simOut = & xsim $snap -tclbatch "scripts/dump_saif.tcl" -testplusarg "`"HEX=$hexPath`"" --log $xsimLog 2>&1
            $ec = $LASTEXITCODE
            $txt = ($simOut | Out-String)

            $hasFail = ($simOut | Where-Object { $_ -cmatch "^(FAIL|ERROR:|FATAL:|Fatal:)" }).Count -gt 0
            $hasPass = ($simOut | Where-Object { $_ -cmatch "^PASS " }).Count -gt 0

            if ($ec -ne 0 -or $hasFail -or -not $hasPass) {
                $simOut | Write-Host
                Write-Error "SAIF simulation failed for $($cfg.Name) / $bench"
                exit 1
            }
            if (-not (Test-Path $saifOut)) {
                Write-Error "SAIF file missing: $saifOut"
                exit 1
            }
            $size = (Get-Item $saifOut).Length
            if ($size -le 0) {
                Write-Error "SAIF file empty (0 bytes): $saifOut"
                exit 1
            }
            $passLine = ($simOut | Where-Object { $_ -cmatch "^PASS" }) -join " | "
            Write-Host ("SAIF OK: {0,-32} ({1,10:N0} bytes) | {2}" -f "$($cfg.Name)_${bench}.saif", $size, $passLine)
        }
    }

    Write-Host ">>> ALL 16 SAIF FILES GENERATED SUCCESSFULLY IN synth/saif/ <<<" -ForegroundColor Green
    exit 0
}
finally {
    Remove-Item Env:SAIF_OUT -ErrorAction SilentlyContinue
    Pop-Location
}
