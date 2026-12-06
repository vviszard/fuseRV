# Vivado xsim batch SAIF switching-activity capture script
# Expects environment variable SAIF_OUT pointing to target .saif output path.

if {![info exists ::env(SAIF_OUT)] || $::env(SAIF_OUT) eq ""} {
    puts "MISSING_SAIF_OUT_ENV"
    exit 1
}

set saif_file $::env(SAIF_OUT)
file mkdir [file dirname $saif_file]

open_saif $saif_file
log_saif [get_objects -r /tb_rv32i/dut/*]
run all
close_saif
quit
