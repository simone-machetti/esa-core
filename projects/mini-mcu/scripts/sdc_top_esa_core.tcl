# -----------------------------------------------------------------------------
# Author: Simone Machetti
# SPDX-License-Identifier: Apache-2.0
# -----------------------------------------------------------------------------
#
# Timing constraints of top_esa_core synthesized on its own, cut from the caches
# it works with in top_mini_mcu. The budgets are the share of the period spent
# outside the block: before each input pin (input delay) and after each output
# pin (output delay). They are set very low on purpose, to measure the highest
# frequency the block reaches by itself; raise them to the share the caches
# really take once that is known. Every timed input is driven by a buffer and
# every output drives a fixed load, so that neither is ideal. The inputs that
# never change after reset and the ports left unconnected in top_mini_mcu are
# not timed. The path groups split the timing report into the paths from the
# input pins to the registers, between registers, from the registers to the
# output pins, and from the input pins straight to the output pins. Sourced
# after the generated constraints (SDC=), so the period is read back from the
# virtual clock of the pins (vclk); the reset is left untimed by the flow.
# -----------------------------------------------------------------------------

# -----------------------------------------------------------------------------
# Budgets (percent of the period), output load (fF) and input driver
# -----------------------------------------------------------------------------
set cache_in_pct  5
set cache_out_pct 5
set irq_in_pct    5
set out_load      10
set in_driver     BUFx2_ASAP7_75t_R

# -----------------------------------------------------------------------------
# Helpers
# -----------------------------------------------------------------------------
proc ports_of {direction patterns} {
    return [get_ports -quiet -filter "direction==$direction" $patterns]
}

proc input_budget {pct driver ports} {
    if {[llength $ports] == 0} { return }
    set period [get_property [get_clocks vclk] period]
    set_input_delay [expr {$period * $pct / 100.0}] -clock vclk $ports
    set_driving_cell -lib_cell $driver -pin Y $ports
}

proc output_budget {pct load ports} {
    if {[llength $ports] == 0} { return }
    set period [get_property [get_clocks vclk] period]
    set_output_delay [expr {$period * $pct / 100.0}] -clock vclk $ports
    set_load $load $ports
}

# -----------------------------------------------------------------------------
# Caches: requests and controls out, responses and status in
# -----------------------------------------------------------------------------
input_budget  $cache_in_pct  $in_driver [ports_of input  {ypb_* icache_* dcache_*}]
output_budget $cache_out_pct $out_load  [ports_of output {ypb_* icache_* dcache_*}]

# -----------------------------------------------------------------------------
# Interrupts and debug request
# -----------------------------------------------------------------------------
input_budget $irq_in_pct $in_driver [ports_of input {irq_i* ipi_i time_irq_i debug_req_i}]

# -----------------------------------------------------------------------------
# Static inputs and ports unconnected in top_mini_mcu
# -----------------------------------------------------------------------------
set_false_path -from [ports_of input  {boot_addr_i* hart_id_i* cvxif_resp_i*}]
set_false_path -to   [ports_of output {rvfi_probes_o* cvxif_req_o*}]

# -----------------------------------------------------------------------------
# Path groups
# -----------------------------------------------------------------------------
group_path -name in_to_reg  -from [get_clocks vclk]  -to [get_clocks clk_i]
group_path -name reg_to_reg -from [get_clocks clk_i] -to [get_clocks clk_i]
group_path -name reg_to_out -from [get_clocks clk_i] -to [get_clocks vclk]
group_path -name in_to_out  -from [get_clocks vclk]  -to [get_clocks vclk]
