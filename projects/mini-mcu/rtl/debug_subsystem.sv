// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Debug subsystem of top_mini_mcu: the RISC-V debug module with its JTAG
//   front end, so a debugger can halt the core, inspect it and load a program.
//   dmi_jtag turns the JTAG pins into requests for dm_top, which raises the
//   debug request of the core and the reset request of the system. The debug
//   module has two bus ports. On its AXI4 slave port, behind an AXI-to-memory
//   bridge, it exposes the debug memory that the core runs while halted. On its
//   AXI4 master port, through a memory-to-AXI bridge, it reads and writes the
//   system memory on behalf of the debugger. It is reset by the external reset
//   only, not by the reset it requests.
// -----------------------------------------------------------------------------

`timescale 1 ns/1 ps

`include "axi/assign.svh"

module debug_subsystem
    import top_esa_core_types_pkg::CVA6Cfg;
    import top_mini_mcu_pkg::*;
    import top_mini_mcu_bus_pkg::*;
(
    input  logic          clk_i,
    input  logic          rst_ni,
    input  logic          jtag_tck_i,
    input  logic          jtag_tms_i,
    input  logic          jtag_trst_ni,
    input  logic          jtag_tdi_i,
    output logic          jtag_tdo_o,
    output logic          debug_req_o,
    output logic          ndmreset_o,
    output axi_mst_req_t  mst_req_o,
    input  axi_mst_resp_t mst_resp_i,
    input  axi_slv_req_t  slv_req_i,
    output axi_slv_resp_t slv_resp_o
);

    dm::dmi_req_t                dmi_req;
    logic                        dmi_req_valid;
    logic                        dmi_req_ready;
    dm::dmi_resp_t               dmi_resp;
    logic                        dmi_resp_valid;
    logic                        dmi_resp_ready;

    logic                        slave_req;
    logic                        slave_we;
    logic [  AXI_ADDR_WIDTH-1:0] slave_addr;
    logic [AXI_DATA_WIDTH/8-1:0] slave_be;
    logic [  AXI_DATA_WIDTH-1:0] slave_wdata;
    logic [  AXI_DATA_WIDTH-1:0] slave_rdata;

    logic                        master_req;
    logic                        master_we;
    /* verilator lint_off UNUSEDSIGNAL */
    logic [  AXI_ADDR_WIDTH-1:0] master_addr;
    /* verilator lint_on UNUSEDSIGNAL */
    logic [AXI_DATA_WIDTH/8-1:0] master_be;
    logic [  AXI_DATA_WIDTH-1:0] master_wdata;
    logic                        master_gnt;
    logic                        master_rvalid;
    logic [  AXI_DATA_WIDTH-1:0] master_rdata;

    AXI_BUS #(
        .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
        .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
        .AXI_ID_WIDTH  (AXI_ID_WIDTH_SLV),
        .AXI_USER_WIDTH(AXI_USER_WIDTH)
    ) slv_axi ();

    `AXI_ASSIGN_FROM_REQ(slv_axi, slv_req_i)
    `AXI_ASSIGN_TO_RESP(slv_resp_o, slv_axi)

    /* verilator lint_off PINCONNECTEMPTY */
    dmi_jtag #(
        .IdcodeValue(JTAG_IDCODE)
    ) dmi_jtag_i (
        .clk_i           (clk_i),
        .rst_ni          (rst_ni),
        .testmode_i      (1'b0),
        .dmi_rst_no      (),
        .dmi_req_o       (dmi_req),
        .dmi_req_valid_o (dmi_req_valid),
        .dmi_req_ready_i (dmi_req_ready),
        .dmi_resp_i      (dmi_resp),
        .dmi_resp_ready_o(dmi_resp_ready),
        .dmi_resp_valid_i(dmi_resp_valid),
        .tck_i           (jtag_tck_i),
        .tms_i           (jtag_tms_i),
        .trst_ni         (jtag_trst_ni),
        .td_i            (jtag_tdi_i),
        .td_o            (jtag_tdo_o),
        .tdo_oe_o        ()
    );
    /* verilator lint_on PINCONNECTEMPTY */

    /* verilator lint_off PINCONNECTEMPTY */
    dm_top #(
        .NrHarts        (1),
        .BusWidth       (AXI_DATA_WIDTH),
        .SelectableHarts(1'b1)
    ) dm_top_i (
        .clk_i           (clk_i),
        .rst_ni          (rst_ni),
        .testmode_i      (1'b0),
        .ndmreset_o      (ndmreset_o),
        .dmactive_o      (),
        .debug_req_o     (debug_req_o),
        .unavailable_i   ('0),
        .hartinfo_i      ({ariane_pkg::DebugHartInfo}),
        .slave_req_i     (slave_req),
        .slave_we_i      (slave_we),
        .slave_addr_i    (slave_addr),
        .slave_be_i      (slave_be),
        .slave_wdata_i   (slave_wdata),
        .slave_rdata_o   (slave_rdata),
        .master_req_o    (master_req),
        .master_add_o    (master_addr),
        .master_we_o     (master_we),
        .master_wdata_o  (master_wdata),
        .master_be_o     (master_be),
        .master_gnt_i    (master_gnt),
        .master_r_valid_i(master_rvalid),
        .master_r_rdata_i(master_rdata),
        .dmi_rst_ni      (rst_ni),
        .dmi_req_valid_i (dmi_req_valid),
        .dmi_req_ready_o (dmi_req_ready),
        .dmi_req_i       (dmi_req),
        .dmi_resp_valid_o(dmi_resp_valid),
        .dmi_resp_ready_i(dmi_resp_ready),
        .dmi_resp_o      (dmi_resp)
    );
    /* verilator lint_on PINCONNECTEMPTY */

    /* verilator lint_off PINCONNECTEMPTY */
    axi2mem #(
        .AXI_ID_WIDTH  (AXI_ID_WIDTH_SLV),
        .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
        .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
        .AXI_USER_WIDTH(AXI_USER_WIDTH)
    ) dm_axi2mem_i (
        .clk_i (clk_i),
        .rst_ni(rst_ni),
        .slave (slv_axi),
        .req_o (slave_req),
        .we_o  (slave_we),
        .addr_o(slave_addr),
        .be_o  (slave_be),
        .user_o(),
        .data_o(slave_wdata),
        .user_i('0),
        .data_i(slave_rdata)
    );
    /* verilator lint_on PINCONNECTEMPTY */

    /* verilator lint_off PINCONNECTEMPTY */
    axi_adapter #(
        .CVA6Cfg   (CVA6Cfg),
        .DATA_WIDTH(AXI_DATA_WIDTH),
        .axi_req_t (axi_mst_req_t),
        .axi_rsp_t (axi_mst_resp_t)
    ) dm_mem2axi_i (
        .clk_i                (clk_i),
        .rst_ni               (rst_ni),
        .req_i                (master_req),
        .type_i               (ariane_pkg::SINGLE_REQ),
        .amo_i                (ariane_pkg::AMO_NONE),
        .gnt_o                (master_gnt),
        .addr_i               (master_addr[CVA6Cfg.XLEN-1:0]),
        .we_i                 (master_we),
        .wdata_i              (master_wdata),
        .be_i                 (master_be),
        .size_i               (2'b11),
        .id_i                 ('0),
        .valid_o              (master_rvalid),
        .rdata_o              (master_rdata),
        .id_o                 (),
        .critical_word_o      (),
        .critical_word_valid_o(),
        .axi_req_o            (mst_req_o),
        .axi_resp_i           (mst_resp_i)
    );
    /* verilator lint_on PINCONNECTEMPTY */

endmodule
