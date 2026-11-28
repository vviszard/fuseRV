# Vivado Batch Ablation Synthesis Script — RV32I Single-Cycle Processor
# Target: Artix-7 xc7a35tcsg324-1 | Clock: 20.000 ns (50 MHz)

set_param general.maxThreads 2

set script_dir [file dirname [file normalize [info script]]]
set proj_root  [file dirname $script_dir]
set rtl_files  [lsort [glob [file join $proj_root "rtl" "*.sv"]]]
set report_dir [file join $script_dir "reports"]
set imem_hex   [file join $proj_root "programs" "fusion.hex"]

file mkdir $report_dir

set configs {
    {baseline     0 0 0}
    {power_opt    1 1 0}
    {fusion_only  0 0 1}
    {all_combined 1 1 1}
}

foreach cfg $configs {
    lassign $cfg cfg_name ss nw fus

    puts "============================================================"
    puts " Vivado Batch Synth: $cfg_name (SS=$ss NW=$nw FUS=$fus)"
    puts " Part: xc7a35tcsg324-1 | IMEM: $imem_hex"
    puts "============================================================"

    read_verilog -sv $rtl_files

    synth_design -top rv32i_top -part xc7a35tcsg324-1 \
        -generic ENABLE_SILENT_STORE=$ss \
        -generic ENABLE_NARROW_ALU=$nw \
        -generic ENABLE_FUSION=$fus \
        -generic IMEM_INIT_FILE=$imem_hex

    create_clock -period 20.000 -name clk [get_ports clk]

    report_utilization    -file [file join $report_dir "${cfg_name}_utilization.rpt"]
    report_timing_summary -max_paths 10 -input_pins -file [file join $report_dir "${cfg_name}_timing.rpt"]
    report_power          -file [file join $report_dir "${cfg_name}_power.rpt"]

    close_design
}

puts "============================================================"
puts " ALL 4 ABLATION SYNTHESIS RUNS COMPLETED SUCCESSFULLY"
puts " Reports saved in: $report_dir"
puts "============================================================"
