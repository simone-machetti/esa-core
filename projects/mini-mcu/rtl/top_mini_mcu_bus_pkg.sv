// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Bus types shared by the subsystems of top_mini_mcu. An AXI4 bus crosses a
//   subsystem boundary as one request and one response struct. There are two
//   sets: axi_mst for the master side of the crossbar (the CPU and the debug
//   module), and axi_slv for its slave side, whose ID is wider by the bits the
//   crossbar adds to tell the masters apart. The address, data, user and ID
//   widths come from the configuration of the core. apb_req_t and apb_rsp_t are
//   the 32-bit APB bus of the peripherals.
// -----------------------------------------------------------------------------

`timescale 1 ns/1 ps

`include "axi/typedef.svh"
`include "apb/typedef.svh"

package top_mini_mcu_bus_pkg;

    import top_esa_core_types_pkg::CVA6Cfg;

    localparam int AXI_ADDR_WIDTH   = CVA6Cfg.AxiAddrWidth;
    localparam int AXI_DATA_WIDTH   = CVA6Cfg.AxiDataWidth;
    localparam int AXI_USER_WIDTH   = CVA6Cfg.AxiUserWidth;
    localparam int AXI_ID_WIDTH_MST = CVA6Cfg.AxiIdWidth;
    localparam int AXI_ID_WIDTH_SLV = AXI_ID_WIDTH_MST + $clog2(top_mini_mcu_pkg::NUM_MASTERS);

    typedef logic [  AXI_ADDR_WIDTH-1:0] axi_addr_t;
    typedef logic [  AXI_DATA_WIDTH-1:0] axi_data_t;
    typedef logic [AXI_DATA_WIDTH/8-1:0] axi_strb_t;
    typedef logic [  AXI_USER_WIDTH-1:0] axi_user_t;
    typedef logic [AXI_ID_WIDTH_MST-1:0] axi_id_mst_t;
    typedef logic [AXI_ID_WIDTH_SLV-1:0] axi_id_slv_t;

    `AXI_TYPEDEF_ALL(axi_mst, axi_addr_t, axi_id_mst_t, axi_data_t, axi_strb_t, axi_user_t)
    `AXI_TYPEDEF_ALL(axi_slv, axi_addr_t, axi_id_slv_t, axi_data_t, axi_strb_t, axi_user_t)

    typedef logic [31:0] apb_addr_t;
    typedef logic [31:0] apb_data_t;
    typedef logic [ 3:0] apb_strb_t;

    `APB_TYPEDEF_REQ_T(apb_req_t, apb_addr_t, apb_data_t, apb_strb_t)
    `APB_TYPEDEF_RESP_T(apb_rsp_t, apb_data_t)

endpackage
