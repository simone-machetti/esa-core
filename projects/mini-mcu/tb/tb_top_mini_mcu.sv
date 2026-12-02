// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Testbench for top_mini_mcu: runs a bare-metal program built by the flow.
//   The plusargs SW_BUILD_DIR and SW give the folder of the built images and
//   the name of the program. While the reset is active, boot_rom.bin is written
//   into the boot ROM and, unless PRELOAD is 0, <SW>.bin into the initial
//   contents of the RAM, both packed into 64-bit words. With BOOT_SELECT the
//   core does not start the program: it waits in the boot ROM for a debugger,
//   which starts the preloaded program or, with an empty RAM, loads it first. A
//   UART receiver prints every character the program sends, at 32 clock cycles
//   per bit. The run ends when the program writes tohost, the last 16 bytes of
//   the RAM: bit 0 is set and the bits above are the exit code, 0 for a pass.
//   It ends with a fatal error on any other exit code, or when the program has
//   not ended after MAX_CYCLES clock cycles. The real-time clock of the CLINT
//   ticks every 16 clock cycles. The JTAG port of the system is the port of the
//   testbench: the C++ top (tb_top_mini_mcu.cpp) drives it, from a debugger or
//   idle. Dumps activity.vcd, limited to the pipeline, when compiled with VCD.
//   The DUT instance is named dut.
//
// Parameters:
//   MAX_CYCLES  - clock cycles after which the run is stopped as failed; 0 for
//                 no limit
//   BOOT_SELECT - boot ROM entry: 0 jumps to the program in the RAM, 1 waits
//                 for the debugger
//   PRELOAD     - 1 writes the program into the RAM, 0 leaves the RAM empty
// -----------------------------------------------------------------------------

`timescale 1 ns/1 ps

`ifndef CLK_PERIOD_NS
`define CLK_PERIOD_NS 10
`endif

/* verilator lint_off UNUSEDSIGNAL */
/* verilator lint_off PINCONNECTEMPTY */

module tb_top_mini_mcu
    import top_mini_mcu_pkg::*;
#(
    parameter int MAX_CYCLES  = 1000000,
    parameter bit BOOT_SELECT = 1'b0,
    parameter bit PRELOAD     = 1'b1
)(
    input  logic jtag_tck_i,
    input  logic jtag_tms_i,
    input  logic jtag_tdi_i,
    output logic jtag_tdo_o
);

    localparam real CLK_PERIOD = `CLK_PERIOD_NS;
    localparam real CLK_HALF   = CLK_PERIOD / 2.0;
    localparam real RTC_HALF   = CLK_PERIOD * 8.0;

    localparam int          RESET_CYCLES    = 8;
    localparam int          UART_BIT_CYCLES = 32;
    localparam logic [63:0] TOHOST_ADDR     = RAM_BASE + RAM_SIZE - 64'd16;

    logic        clk_i;
    logic        rst_ni;
    logic        rtc_i;
    logic        uart_tx;
    logic [ 7:0] uart_char;
    logic        tohost_valid;
    logic [30:0] exit_code;

    string sw_build_dir;
    string sw;
    int    fd;
    int    c;
    int    cycles;

    top_mini_mcu dut (
        .clk_i        (clk_i),
        .rst_ni       (rst_ni),
        .boot_select_i(BOOT_SELECT),
        .rtc_i        (rtc_i),
        .jtag_tck_i   (jtag_tck_i),
        .jtag_tms_i   (jtag_tms_i),
        .jtag_trst_ni (rst_ni),
        .jtag_tdi_i   (jtag_tdi_i),
        .jtag_tdo_o   (jtag_tdo_o),
        .uart_rx_i    (1'b1),
        .uart_tx_o    (uart_tx)
    );

    assign tohost_valid = dut.memory_subsystem_i.ram_req && dut.memory_subsystem_i.ram_we &&
                          (dut.memory_subsystem_i.ram_addr == TOHOST_ADDR);
    assign exit_code    = dut.memory_subsystem_i.ram_wdata[31:1];

    initial clk_i = 1'b0;
    always #(CLK_HALF) clk_i = ~clk_i;

    initial rtc_i = 1'b0;
    always #(RTC_HALF) rtc_i = ~rtc_i;

    function automatic int open_image(input string name);
        int image = $fopen({sw_build_dir, "/", name, ".bin"}, "rb");
        if (image == 0) begin
            $error("cannot open %s/%s.bin", sw_build_dir, name);
            $fatal;
        end
        return image;
    endfunction

    initial begin
        forever begin
            @(negedge uart_tx);
            repeat (UART_BIT_CYCLES + UART_BIT_CYCLES / 2) @(posedge clk_i);
            for (int i = 0; i < 8; i++) begin
                uart_char[i] = uart_tx;
                repeat (UART_BIT_CYCLES) @(posedge clk_i);
            end
            $write("%c", uart_char);
            if (uart_char == "\n") begin
                $fflush();
            end
        end
    end

    initial begin
        if (!$value$plusargs("SW_BUILD_DIR=%s", sw_build_dir) || !$value$plusargs("SW=%s", sw)) begin
            $error("no program: set SW_DIR");
            $fatal;
        end
        $display("\nStarting top_mini_mcu verification (program %s)...\n", sw);
`ifdef VCD
        $dumpfile("activity.vcd");
        $dumpvars(0, dut.cpu_subsystem_i.top_esa_core_i);
`endif

        rst_ni = 1'b0;
        @(posedge clk_i);

        fd = open_image("boot_rom");
        c  = $fgetc(fd);
        for (int i = 0; c >= 0; i++) begin
            dut.memory_subsystem_i.boot_rom_i.mem[i/8][8*(i%8) +: 8] = c[7:0];
            c = $fgetc(fd);
        end
        $fclose(fd);

        if (PRELOAD) begin
            fd = open_image(sw);
            c  = $fgetc(fd);
            for (int i = 0; c >= 0; i++) begin
                dut.memory_subsystem_i.ram_i.init_val[i/8][8*(i%8) +: 8] = c[7:0];
                c = $fgetc(fd);
            end
            $fclose(fd);
        end

        repeat (RESET_CYCLES) @(posedge clk_i);
        rst_ni = 1'b1;

        for (cycles = 0; (MAX_CYCLES == 0 || cycles < MAX_CYCLES) && !tohost_valid; cycles++) begin
            @(posedge clk_i);
        end

`ifdef VCD
        $dumpoff;
`endif
        if (!tohost_valid) begin
            $error("top_mini_mcu: program %s did not end in %0d cycles", sw, MAX_CYCLES);
            $fatal;
        end
        if (exit_code != '0) begin
            $error("top_mini_mcu: program %s FAILED with exit code %0d", sw, exit_code);
            $fatal;
        end
        $display("\ntop_mini_mcu: program %s PASSED in %0d cycles!\n", sw, cycles);
        $finish;
    end

endmodule
