# Vivado Batch Post-Route Out-of-Context Implementation & SAIF Power Script
# Target: Artix-7 xc7a35tcsg324-1 | Clock: 20.000 ns (50 MHz) | 4 KB IMEM/DMEM

set_param general.maxThreads 2

set script_dir [file dirname [file normalize [info script]]]
set proj_root  [file dirname $script_dir]
set rtl_files  [lsort [glob [file join $proj_root "rtl" "*.sv"]]]
set report_dir [file join $script_dir "reports_impl"]
set saif_dir   [file join $script_dir "saif"]
set imem_hex   [file join $proj_root "programs" "fusion.hex"]

file mkdir $report_dir

set configs {
    {baseline     0 0 0}
    {power_opt    1 1 0}
    {fusion_only  0 0 1}
    {all_combined 1 1 1}
}

set benchmarks {sparse_stream crc32 fusion c_ctrl_loop}

foreach cfg $configs {
    lassign $cfg cfg_name ss nw fus

    puts "============================================================"
    puts " Vivado Post-Route Impl: $cfg_name (SS=$ss NW=$nw FUS=$fus)"
    puts " Part: xc7a35tcsg324-1 | OOC | IMEM/DMEM=1024 words (4 KB)"
    puts "============================================================"

    read_verilog -sv $rtl_files

    synth_design -top rv32i_top -part xc7a35tcsg324-1 -mode out_of_context \
        -generic ENABLE_SILENT_STORE=$ss \
        -generic ENABLE_NARROW_ALU=$nw \
        -generic ENABLE_FUSION=$fus \
        -generic IMEM_WORDS=1024 \
        -generic DMEM_WORDS=1024 \
        -generic IMEM_INIT_FILE=$imem_hex

    create_clock -period 20.000 -name clk [get_ports clk]

    opt_design
    place_design
    route_design

    report_utilization    -file [file join $report_dir "${cfg_name}_utilization.rpt"]
    report_timing_summary -max_paths 10 -input_pins -file [file join $report_dir "${cfg_name}_timing.rpt"]

    foreach bench $benchmarks {
        set saif_file [file join $saif_dir "${cfg_name}_${bench}.saif"]
        set pwr_rpt   [file join $report_dir "${cfg_name}_${bench}_power.rpt"]
        puts "--- SAIF Power Analysis: $cfg_name / $bench ($saif_file) ---"
        reset_switching_activity [get_nets -hierarchical *]
        read_saif -strip_path tb_rv32i/dut $saif_file
        report_power -file $pwr_rpt
    }

    close_design
}

puts "============================================================"
puts " ALL 4 POST-ROUTE BUILDS + 16 SAIF POWER REPORTS COMPLETE"
puts " Reports saved in: $report_dir"
puts "============================================================"
