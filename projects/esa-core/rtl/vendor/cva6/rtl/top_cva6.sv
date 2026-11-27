// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.0
//
// Description:
//   Top-level of the CVA6 core. Builds the configuration from top_cva6_pkg and
//   the types that depend on it, and instantiates cva6_top. It replaces the
//   cva6_example_obi and cva6_example_axi top-levels of the CVA6 repository
//   (Thales), from which the type declarations are taken. The module has no
//   parameters: the configuration is set by the knobs of top_cva6_pkg (the
//   defines XLEN, DUAL_ISSUE, CACHE, FPU and CVXIF).
//
//   The memory port follows the CACHE knob. Without caches, noc_req_o and
//   noc_resp_i carry the OBI buses of the pipeline (obi_noc_req_t and
//   obi_noc_resp_t) and the core is instantiated in gen_obi; with caches they
//   carry one AXI bus (axi_noc_req_t and axi_noc_resp_t) and the core is
//   instantiated in gen_axi. Both ports are plain vectors, as wide as the type
//   in use, because the type of a port cannot depend on a constant: the other
//   side casts them to the type.
//
//   Defining RVFI_ENABLE gives rvfi_probes_o its fields, for a testbench that
//   traces the core. Without it the port is two unused bits, which keeps more
//   than a thousand ports out of an implementation run.
// -----------------------------------------------------------------------------

`include "rvfi_types.svh"
`include "cvxif_types.svh"
`include "obi_typedef.svh"
`include "axi_types.svh"

module top_cva6
    import ariane_pkg::*;
#(
    localparam config_pkg::cva6_cfg_t CVA6Cfg =
        build_config_pkg::build_config(top_cva6_pkg::cva6_cfg),

    localparam type rvfi_probes_instr_t = `RVFI_PROBES_INSTR_T(CVA6Cfg),
    localparam type rvfi_probes_csr_t   = `RVFI_PROBES_CSR_T(CVA6Cfg),
    localparam type rvfi_probes_t       = struct packed {
`ifdef RVFI_ENABLE
        rvfi_probes_csr_t   csr;
        rvfi_probes_instr_t instr;
`else
        logic csr;
        logic instr;
`endif
    },

    localparam type obi_fetch_a_optional_t = `OBI_CFG_ALL_A_OPTIONAL_T(CVA6Cfg.ObiFetchbusCfg),
    localparam type obi_fetch_a_chan_t     = `OBI_CFG_A_CHAN_T(CVA6Cfg.ObiFetchbusCfg, obi_fetch_a_optional_t),
    localparam type obi_fetch_req_t        = `OBI_CFG_INTEGRITY_REQ_T(obi_fetch_a_chan_t),
    localparam type obi_fetch_r_optional_t = `OBI_CFG_ALL_R_OPTIONAL_T(CVA6Cfg.ObiFetchbusCfg),
    localparam type obi_fetch_r_chan_t     = `OBI_CFG_R_CHAN_T(CVA6Cfg.ObiFetchbusCfg, obi_fetch_r_optional_t),
    localparam type obi_fetch_rsp_t        = `OBI_CFG_INTEGRITY_RSP_T(obi_fetch_r_chan_t),

    localparam type obi_store_a_optional_t = `OBI_CFG_ALL_A_OPTIONAL_T(CVA6Cfg.ObiStorebusCfg),
    localparam type obi_store_a_chan_t     = `OBI_CFG_A_CHAN_T(CVA6Cfg.ObiStorebusCfg, obi_store_a_optional_t),
    localparam type obi_store_req_t        = `OBI_CFG_INTEGRITY_REQ_T(obi_store_a_chan_t),
    localparam type obi_store_r_optional_t = `OBI_CFG_ALL_R_OPTIONAL_T(CVA6Cfg.ObiStorebusCfg),
    localparam type obi_store_r_chan_t     = `OBI_CFG_R_CHAN_T(CVA6Cfg.ObiStorebusCfg, obi_store_r_optional_t),
    localparam type obi_store_rsp_t        = `OBI_CFG_INTEGRITY_RSP_T(obi_store_r_chan_t),

    localparam type obi_amo_a_optional_t = `OBI_CFG_ALL_A_OPTIONAL_T(CVA6Cfg.ObiAmobusCfg),
    localparam type obi_amo_a_chan_t     = `OBI_CFG_A_CHAN_T(CVA6Cfg.ObiAmobusCfg, obi_amo_a_optional_t),
    localparam type obi_amo_req_t        = `OBI_CFG_INTEGRITY_REQ_T(obi_amo_a_chan_t),
    localparam type obi_amo_r_optional_t = `OBI_CFG_ALL_R_OPTIONAL_T(CVA6Cfg.ObiAmobusCfg),
    localparam type obi_amo_r_chan_t     = `OBI_CFG_R_CHAN_T(CVA6Cfg.ObiAmobusCfg, obi_amo_r_optional_t),
    localparam type obi_amo_rsp_t        = `OBI_CFG_INTEGRITY_RSP_T(obi_amo_r_chan_t),

    localparam type obi_load_a_optional_t = `OBI_CFG_ALL_A_OPTIONAL_T(CVA6Cfg.ObiLoadbusCfg),
    localparam type obi_load_a_chan_t     = `OBI_CFG_A_CHAN_T(CVA6Cfg.ObiLoadbusCfg, obi_load_a_optional_t),
    localparam type obi_load_req_t        = `OBI_CFG_INTEGRITY_REQ_T(obi_load_a_chan_t),
    localparam type obi_load_r_optional_t = `OBI_CFG_ALL_R_OPTIONAL_T(CVA6Cfg.ObiLoadbusCfg),
    localparam type obi_load_r_chan_t     = `OBI_CFG_R_CHAN_T(CVA6Cfg.ObiLoadbusCfg, obi_load_r_optional_t),
    localparam type obi_load_rsp_t        = `OBI_CFG_INTEGRITY_RSP_T(obi_load_r_chan_t),

    localparam type obi_mmu_ptw_a_optional_t = `OBI_CFG_ALL_A_OPTIONAL_T(CVA6Cfg.ObiMmuPtwbusCfg),
    localparam type obi_mmu_ptw_a_chan_t     = `OBI_CFG_A_CHAN_T(CVA6Cfg.ObiMmuPtwbusCfg, obi_mmu_ptw_a_optional_t),
    localparam type obi_mmu_ptw_req_t        = `OBI_CFG_INTEGRITY_REQ_T(obi_mmu_ptw_a_chan_t),
    localparam type obi_mmu_ptw_r_optional_t = `OBI_CFG_ALL_R_OPTIONAL_T(CVA6Cfg.ObiMmuPtwbusCfg),
    localparam type obi_mmu_ptw_r_chan_t     = `OBI_CFG_R_CHAN_T(CVA6Cfg.ObiMmuPtwbusCfg, obi_mmu_ptw_r_optional_t),
    localparam type obi_mmu_ptw_rsp_t        = `OBI_CFG_INTEGRITY_RSP_T(obi_mmu_ptw_r_chan_t),

    localparam type obi_zcmt_a_optional_t = `OBI_CFG_ALL_A_OPTIONAL_T(CVA6Cfg.ObiZcmtbusCfg),
    localparam type obi_zcmt_a_chan_t     = `OBI_CFG_A_CHAN_T(CVA6Cfg.ObiZcmtbusCfg, obi_zcmt_a_optional_t),
    localparam type obi_zcmt_req_t        = `OBI_CFG_INTEGRITY_REQ_T(obi_zcmt_a_chan_t),
    localparam type obi_zcmt_r_optional_t = `OBI_CFG_ALL_R_OPTIONAL_T(CVA6Cfg.ObiZcmtbusCfg),
    localparam type obi_zcmt_r_chan_t     = `OBI_CFG_R_CHAN_T(CVA6Cfg.ObiZcmtbusCfg, obi_zcmt_r_optional_t),
    localparam type obi_zcmt_rsp_t        = `OBI_CFG_INTEGRITY_RSP_T(obi_zcmt_r_chan_t),
    localparam type obi_noc_req_t = struct packed {
        obi_fetch_req_t   obi_fetch_req;
        obi_store_req_t   obi_store_req;
        obi_load_req_t    obi_load_req;
        obi_amo_req_t     obi_amo_req;
        obi_mmu_ptw_req_t obi_mmu_ptw_req;
        obi_zcmt_req_t    obi_zcmt_req;
    },
    localparam type obi_noc_resp_t = struct packed {
        obi_fetch_rsp_t   obi_fetch_rsp;
        obi_store_rsp_t   obi_store_rsp;
        obi_load_rsp_t    obi_load_rsp;
        obi_amo_rsp_t     obi_amo_rsp;
        obi_mmu_ptw_rsp_t obi_mmu_ptw_rsp;
        obi_zcmt_rsp_t    obi_zcmt_rsp;
    },

    localparam type axi_ar_chan_t  = `AXI_AR_CHAN_T(CVA6Cfg),
    localparam type axi_aw_chan_t  = `AXI_AW_CHAN_T(CVA6Cfg),
    localparam type axi_w_chan_t   = `AXI_W_CHAN_T(CVA6Cfg),
    localparam type axi_b_chan_t   = `AXI_B_CHAN_T(CVA6Cfg),
    localparam type axi_r_chan_t   = `AXI_R_CHAN_T(CVA6Cfg),
    localparam type axi_noc_req_t  = `AXI_REQ_T(CVA6Cfg),
    localparam type axi_noc_resp_t = `AXI_RSP_T(CVA6Cfg),

    localparam bit CACHE          = (CVA6Cfg.MemSubsystem != config_pkg::MEM_OBI),
    localparam int NOC_REQ_WIDTH  = CACHE ? $bits(axi_noc_req_t)  : $bits(obi_noc_req_t),
    localparam int NOC_RESP_WIDTH = CACHE ? $bits(axi_noc_resp_t) : $bits(obi_noc_resp_t),

    localparam type readregflags_t      = `READREGFLAGS_T(CVA6Cfg),
    localparam type writeregflags_t     = `WRITEREGFLAGS_T(CVA6Cfg),
    localparam type id_t                = `ID_T(CVA6Cfg),
    localparam type hartid_t            = `HARTID_T(CVA6Cfg),
    localparam type x_compressed_req_t  = `X_COMPRESSED_REQ_T(CVA6Cfg, hartid_t),
    localparam type x_compressed_resp_t = `X_COMPRESSED_RESP_T(CVA6Cfg),
    localparam type x_issue_req_t       = `X_ISSUE_REQ_T(CVA6Cfg, hartid_t, id_t),
    localparam type x_issue_resp_t      = `X_ISSUE_RESP_T(CVA6Cfg, writeregflags_t, readregflags_t),
    localparam type x_register_t        = `X_REGISTER_T(CVA6Cfg, hartid_t, id_t, readregflags_t),
    localparam type x_commit_t          = `X_COMMIT_T(CVA6Cfg, hartid_t, id_t),
    localparam type x_result_t          = `X_RESULT_T(CVA6Cfg, hartid_t, id_t, writeregflags_t),
    localparam type cvxif_req_t         =
        `CVXIF_REQ_T(CVA6Cfg, x_compressed_req_t, x_issue_req_t, x_register_t, x_commit_t),
    localparam type cvxif_resp_t        =
        `CVXIF_RESP_T(CVA6Cfg, x_compressed_resp_t, x_issue_resp_t, x_result_t)
)(
    input  logic                      clk_i,
    input  logic                      rst_ni,
    input  logic [  CVA6Cfg.VLEN-1:0] boot_addr_i,
    input  logic [  CVA6Cfg.XLEN-1:0] hart_id_i,
    input  logic [               1:0] irq_i,
    input  logic                      ipi_i,
    input  logic                      time_irq_i,
    input  logic                      debug_req_i,
    output rvfi_probes_t              rvfi_probes_o,
    output cvxif_req_t                cvxif_req_o,
    input  cvxif_resp_t               cvxif_resp_i,
    output logic [ NOC_REQ_WIDTH-1:0] noc_req_o,
    input  logic [NOC_RESP_WIDTH-1:0] noc_resp_i,
    output logic [               3:0] dcls_alarm_o
);

    if (!(CVA6Cfg.XLEN inside {32, 64})) begin : gen_bad_xlen
        $fatal(1, "XLEN must be 32 or 64");
    end

    if (!CACHE) begin : gen_obi

        obi_noc_req_t  noc_req;
        obi_noc_resp_t noc_resp;

        assign noc_req_o = noc_req;
        assign noc_resp  = noc_resp_i;

        cva6_top #(
            .CVA6Cfg      (CVA6Cfg),
            .rvfi_probes_t(rvfi_probes_t),
            .noc_req_t    (obi_noc_req_t),
            .noc_resp_t   (obi_noc_resp_t)
        ) cva6_top_i (
            .clk_i        (clk_i),
            .rst_ni       (rst_ni),
            .boot_addr_i  (boot_addr_i),
            .hart_id_i    (hart_id_i),
            .irq_i        (irq_i),
            .ipi_i        (ipi_i),
            .time_irq_i   (time_irq_i),
            .debug_req_i  (debug_req_i),
            .rvfi_probes_o(rvfi_probes_o),
            .cvxif_req_o  (cvxif_req_o),
            .cvxif_resp_i (cvxif_resp_i),
            .noc_req_o    (noc_req),
            .noc_resp_i   (noc_resp),
            .dcls_alarm_o (dcls_alarm_o)
        );

    end else begin : gen_axi

        axi_noc_req_t  noc_req;
        axi_noc_resp_t noc_resp;

        assign noc_req_o = noc_req;
        assign noc_resp  = noc_resp_i;

        cva6_top #(
            .CVA6Cfg      (CVA6Cfg),
            .rvfi_probes_t(rvfi_probes_t),
            .noc_req_t    (axi_noc_req_t),
            .noc_resp_t   (axi_noc_resp_t)
        ) cva6_top_i (
            .clk_i        (clk_i),
            .rst_ni       (rst_ni),
            .boot_addr_i  (boot_addr_i),
            .hart_id_i    (hart_id_i),
            .irq_i        (irq_i),
            .ipi_i        (ipi_i),
            .time_irq_i   (time_irq_i),
            .debug_req_i  (debug_req_i),
            .rvfi_probes_o(rvfi_probes_o),
            .cvxif_req_o  (cvxif_req_o),
            .cvxif_resp_i (cvxif_resp_i),
            .noc_req_o    (noc_req),
            .noc_resp_i   (noc_resp),
            .dcls_alarm_o (dcls_alarm_o)
        );

    end

endmodule
