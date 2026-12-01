// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Memory subsystem of top_mini_mcu: the boot ROM and the RAM, each behind an
//   AXI-to-memory bridge on its own AXI4 slave port. The RAM array is
//   behavioural, holds 64-bit words, and starts at zero; a testbench preloads
//   the program into it. The boot ROM holds the code the core runs after reset.
//   An atomics adapter in front of the RAM bridge resolves the atomic bursts
//   and the exclusive accesses that the data cache sends for the A extension
//   into plain reads and writes.
// -----------------------------------------------------------------------------

`timescale 1 ns/1 ps

`include "axi/assign.svh"

module memory_subsystem
    import top_mini_mcu_pkg::*;
    import top_mini_mcu_bus_pkg::*;
(
    input  logic          clk_i,
    input  logic          rst_ni,
    input  axi_slv_req_t  rom_req_i,
    output axi_slv_resp_t rom_resp_o,
    input  axi_slv_req_t  ram_req_i,
    output axi_slv_resp_t ram_resp_o
);

    localparam int ROM_NUM_WORDS = int'(BOOT_ROM_SIZE / 8);
    localparam int RAM_NUM_WORDS = int'(RAM_SIZE / 8);

    logic                        rom_req;
    /* verilator lint_off UNUSEDSIGNAL */
    logic [  AXI_ADDR_WIDTH-1:0] rom_addr;
    /* verilator lint_on UNUSEDSIGNAL */
    logic [  AXI_DATA_WIDTH-1:0] rom_rdata;

    logic                        ram_req;
    logic                        ram_we;
    logic [  AXI_ADDR_WIDTH-1:0] ram_addr;
    logic [AXI_DATA_WIDTH/8-1:0] ram_be;
    logic [  AXI_DATA_WIDTH-1:0] ram_wdata;
    logic [  AXI_DATA_WIDTH-1:0] ram_rdata;

    AXI_BUS #(
        .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
        .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
        .AXI_ID_WIDTH  (AXI_ID_WIDTH_SLV),
        .AXI_USER_WIDTH(AXI_USER_WIDTH)
    ) rom_axi ();

    AXI_BUS #(
        .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
        .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
        .AXI_ID_WIDTH  (AXI_ID_WIDTH_SLV),
        .AXI_USER_WIDTH(AXI_USER_WIDTH)
    ) ram_axi ();

    AXI_BUS #(
        .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
        .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
        .AXI_ID_WIDTH  (AXI_ID_WIDTH_SLV),
        .AXI_USER_WIDTH(AXI_USER_WIDTH)
    ) ram_mem_axi ();

    `AXI_ASSIGN_FROM_REQ(rom_axi, rom_req_i)
    `AXI_ASSIGN_TO_RESP(rom_resp_o, rom_axi)
    `AXI_ASSIGN_FROM_REQ(ram_axi, ram_req_i)
    `AXI_ASSIGN_TO_RESP(ram_resp_o, ram_axi)

    /* verilator lint_off PINCONNECTEMPTY */
    axi2mem #(
        .AXI_ID_WIDTH  (AXI_ID_WIDTH_SLV),
        .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
        .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
        .AXI_USER_WIDTH(AXI_USER_WIDTH)
    ) rom_axi2mem_i (
        .clk_i (clk_i),
        .rst_ni(rst_ni),
        .slave (rom_axi),
        .req_o (rom_req),
        .we_o  (),
        .addr_o(rom_addr),
        .be_o  (),
        .user_o(),
        .data_o(),
        .user_i('0),
        .data_i(rom_rdata)
    );
    /* verilator lint_on PINCONNECTEMPTY */

    boot_rom #(
        .NUM_WORDS(ROM_NUM_WORDS)
    ) boot_rom_i (
        .clk_i  (clk_i),
        .req_i  (rom_req),
        .addr_i (rom_addr[$clog2(ROM_NUM_WORDS)+2:3]),
        .rdata_o(rom_rdata)
    );

    axi_riscv_atomics_wrap #(
        .AXI_ADDR_WIDTH    (AXI_ADDR_WIDTH),
        .AXI_DATA_WIDTH    (AXI_DATA_WIDTH),
        .AXI_ID_WIDTH      (AXI_ID_WIDTH_SLV),
        .AXI_USER_WIDTH    (AXI_USER_WIDTH),
        .AXI_MAX_WRITE_TXNS(1),
        .RISCV_WORD_WIDTH  (AXI_DATA_WIDTH)
    ) ram_atomics_i (
        .clk_i (clk_i),
        .rst_ni(rst_ni),
        .mst   (ram_mem_axi),
        .slv   (ram_axi)
    );

    /* verilator lint_off PINCONNECTEMPTY */
    axi2mem #(
        .AXI_ID_WIDTH  (AXI_ID_WIDTH_SLV),
        .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
        .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
        .AXI_USER_WIDTH(AXI_USER_WIDTH)
    ) ram_axi2mem_i (
        .clk_i (clk_i),
        .rst_ni(rst_ni),
        .slave (ram_mem_axi),
        .req_o (ram_req),
        .we_o  (ram_we),
        .addr_o(ram_addr),
        .be_o  (ram_be),
        .user_o(),
        .data_o(ram_wdata),
        .user_i('0),
        .data_i(ram_rdata)
    );
    /* verilator lint_on PINCONNECTEMPTY */

    tc_sram #(
        .NumWords (RAM_NUM_WORDS),
        .DataWidth(AXI_DATA_WIDTH),
        .NumPorts (1),
        .SimInit  ("zeros")
    ) ram_i (
        .clk_i  (clk_i),
        .rst_ni (rst_ni),
        .req_i  (ram_req),
        .we_i   (ram_we),
        .addr_i (ram_addr[$clog2(RAM_NUM_WORDS)+2:3]),
        .wdata_i(ram_wdata),
        .be_i   (ram_be),
        .rdata_o(ram_rdata)
    );

endmodule
