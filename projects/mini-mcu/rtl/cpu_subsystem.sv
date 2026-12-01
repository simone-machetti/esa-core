// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   CPU subsystem of top_mini_mcu: the pipeline and its caches, with one AXI4
//   master port. top_esa_core is the pipeline, the only block of the system
//   that is synthesized. cva6_hpdcache_subsystem holds the instruction cache,
//   the data cache and the arbiter that merges both onto the AXI4 port; its
//   memory arrays are behavioural. The two are connected by the six memory
//   buses of the pipeline and the cache control and status signals. The
//   CV-X-IF interface of the pipeline is tied off, its RVFI probes are left
//   open, and the registers of the hardware prefetcher are not driven.
// -----------------------------------------------------------------------------

`timescale 1 ns/1 ps

module cpu_subsystem
    import top_esa_core_types_pkg::*;
    import top_mini_mcu_bus_pkg::*;
(
    input  logic                    clk_i,
    input  logic                    rst_ni,
    input  logic [CVA6Cfg.VLEN-1:0] boot_addr_i,
    input  logic [             1:0] irq_i,
    input  logic                    ipi_i,
    input  logic                    time_irq_i,
    input  logic                    debug_req_i,
    output axi_mst_req_t            axi_req_o,
    input  axi_mst_resp_t           axi_resp_i
);

    logic       icache_enable;
    logic       icache_flush;
    logic       icache_miss;
    logic       dcache_enable;
    logic       dcache_flush;
    logic       dcache_flush_ack;
    logic       dcache_miss;
    logic       dcache_wbuffer_empty;
    logic       dcache_wbuffer_not_ni;
    logic       dcache_scrub_enable;
    logic [5:0] dcache_scrub_period;
    logic       dcache_scrub_cycle;
    logic       dcache_dat_cor_err;
    logic       dcache_dat_unc_err;
    logic       dcache_dir_cor_err;
    logic       dcache_dir_unc_err;

    ypb_fetch_req_t   ypb_fetch_req;
    ypb_fetch_rsp_t   ypb_fetch_rsp;
    ypb_store_req_t   ypb_store_req;
    ypb_store_rsp_t   ypb_store_rsp;
    ypb_amo_req_t     ypb_amo_req;
    ypb_amo_rsp_t     ypb_amo_rsp;
    ypb_load_req_t    ypb_load_req;
    ypb_load_rsp_t    ypb_load_rsp;
    ypb_mmu_ptw_req_t ypb_mmu_ptw_req;
    ypb_mmu_ptw_rsp_t ypb_mmu_ptw_rsp;
    ypb_zcmt_req_t    ypb_zcmt_req;
    ypb_zcmt_rsp_t    ypb_zcmt_rsp;

    /* verilator lint_off PINCONNECTEMPTY */
    top_esa_core top_esa_core_i (
        .clk_i                  (clk_i),
        .rst_ni                 (rst_ni),
        .boot_addr_i            (boot_addr_i),
        .hart_id_i              ('0),
        .irq_i                  (irq_i),
        .ipi_i                  (ipi_i),
        .time_irq_i             (time_irq_i),
        .debug_req_i            (debug_req_i),
        .rvfi_probes_o          (),
        .cvxif_req_o            (),
        .cvxif_resp_i           ('0),
        .icache_enable_o        (icache_enable),
        .icache_flush_o         (icache_flush),
        .icache_miss_i          (icache_miss),
        .ypb_fetch_req_o        (ypb_fetch_req),
        .ypb_fetch_rsp_i        (ypb_fetch_rsp),
        .dcache_enable_o        (dcache_enable),
        .dcache_flush_o         (dcache_flush),
        .dcache_flush_ack_i     (dcache_flush_ack),
        .dcache_miss_i          (dcache_miss),
        .dcache_wbuffer_empty_i (dcache_wbuffer_empty),
        .dcache_wbuffer_not_ni_i(dcache_wbuffer_not_ni),
        .dcache_scrub_enable_o  (dcache_scrub_enable),
        .dcache_scrub_period_o  (dcache_scrub_period),
        .dcache_scrub_cycle_i   (dcache_scrub_cycle),
        .dcache_dat_cor_err_i   (dcache_dat_cor_err),
        .dcache_dat_unc_err_i   (dcache_dat_unc_err),
        .dcache_dir_cor_err_i   (dcache_dir_cor_err),
        .dcache_dir_unc_err_i   (dcache_dir_unc_err),
        .ypb_load_req_o         (ypb_load_req),
        .ypb_load_rsp_i         (ypb_load_rsp),
        .ypb_store_req_o        (ypb_store_req),
        .ypb_store_rsp_i        (ypb_store_rsp),
        .ypb_amo_req_o          (ypb_amo_req),
        .ypb_amo_rsp_i          (ypb_amo_rsp),
        .ypb_mmu_ptw_req_o      (ypb_mmu_ptw_req),
        .ypb_mmu_ptw_rsp_i      (ypb_mmu_ptw_rsp),
        .ypb_zcmt_req_o         (ypb_zcmt_req),
        .ypb_zcmt_rsp_i         (ypb_zcmt_rsp)
    );
    /* verilator lint_on PINCONNECTEMPTY */

    /* verilator lint_off PINCONNECTEMPTY */
    cva6_hpdcache_subsystem #(
        .CVA6Cfg          (CVA6Cfg),
        .ypb_fetch_req_t  (ypb_fetch_req_t),
        .ypb_fetch_rsp_t  (ypb_fetch_rsp_t),
        .ypb_store_req_t  (ypb_store_req_t),
        .ypb_store_rsp_t  (ypb_store_rsp_t),
        .ypb_amo_req_t    (ypb_amo_req_t),
        .ypb_amo_rsp_t    (ypb_amo_rsp_t),
        .ypb_load_req_t   (ypb_load_req_t),
        .ypb_load_rsp_t   (ypb_load_rsp_t),
        .ypb_mmu_ptw_req_t(ypb_mmu_ptw_req_t),
        .ypb_mmu_ptw_rsp_t(ypb_mmu_ptw_rsp_t),
        .ypb_zcmt_req_t   (ypb_zcmt_req_t),
        .ypb_zcmt_rsp_t   (ypb_zcmt_rsp_t),
        .noc_req_t        (axi_mst_req_t),
        .noc_resp_t       (axi_mst_resp_t)
    ) cache_subsystem_i (
        .clk_i                (clk_i),
        .rst_ni               (rst_ni),
        .noc_req_o            (axi_req_o),
        .noc_resp_i           (axi_resp_i),
        .icache_enable_i      (icache_enable),
        .icache_flush_i       (icache_flush),
        .icache_miss_o        (icache_miss),
        .ypb_fetch_req_i      (ypb_fetch_req),
        .ypb_fetch_rsp_o      (ypb_fetch_rsp),
        .dcache_enable_i      (dcache_enable),
        .dcache_scrub_enable_i(dcache_scrub_enable),
        .dcache_scrub_period_i(dcache_scrub_period),
        .dcache_scrub_cycle_o (dcache_scrub_cycle),
        .dcache_dat_cor_err_o (dcache_dat_cor_err),
        .dcache_dat_unc_err_o (dcache_dat_unc_err),
        .dcache_dir_cor_err_o (dcache_dir_cor_err),
        .dcache_dir_unc_err_o (dcache_dir_unc_err),
        .dcache_flush_i       (dcache_flush),
        .dcache_flush_ack_o   (dcache_flush_ack),
        .dcache_miss_o        (dcache_miss),
        .ypb_store_req_i      (ypb_store_req),
        .ypb_store_rsp_o      (ypb_store_rsp),
        .ypb_amo_req_i        (ypb_amo_req),
        .ypb_amo_rsp_o        (ypb_amo_rsp),
        .ypb_load_req_i       (ypb_load_req),
        .ypb_load_rsp_o       (ypb_load_rsp),
        .ypb_mmu_ptw_req_i    (ypb_mmu_ptw_req),
        .ypb_mmu_ptw_rsp_o    (ypb_mmu_ptw_rsp),
        .ypb_zcmt_req_i       (ypb_zcmt_req),
        .ypb_zcmt_rsp_o       (ypb_zcmt_rsp),
        .wbuffer_empty_o      (dcache_wbuffer_empty),
        .wbuffer_not_ni_o     (dcache_wbuffer_not_ni),
        .hwpf_base_set_i      ('0),
        .hwpf_base_i          ('0),
        .hwpf_base_o          (),
        .hwpf_param_set_i     ('0),
        .hwpf_param_i         ('0),
        .hwpf_param_o         (),
        .hwpf_throttle_set_i  ('0),
        .hwpf_throttle_i      ('0),
        .hwpf_throttle_o      (),
        .hwpf_status_o        ()
    );
    /* verilator lint_on PINCONNECTEMPTY */

endmodule
