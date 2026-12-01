// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.0
//
// Description:
//   Top-level of the CVA6 pipeline: the block that is synthesized and
//   optimized. It instantiates cva6_pipeline with the configuration of
//   top_esa_core_pkg and the types of top_esa_core_types_pkg, and checks the
//   configuration at elaboration. It contains the whole CPU from fetch to
//   commit, and no cache: the instruction and data caches sit outside, next to
//   it. The pipeline reaches them through six request and response buses
//   (ypb_fetch, ypb_load, ypb_store, ypb_amo, ypb_mmu_ptw and ypb_zcmt) and
//   the icache_ and dcache_ control and status signals. The lockstep ports of
//   the pipeline are tied off.
//
//   The module has no parameters: the configuration is set by the knobs of
//   top_esa_core_pkg (the defines XLEN, DUAL_ISSUE, FPU and CVXIF).
// -----------------------------------------------------------------------------

`include "utils_macros.svh"

module top_esa_core
    import top_esa_core_types_pkg::*;
(
    input  logic                    clk_i,
    input  logic                    rst_ni,
    input  logic [CVA6Cfg.VLEN-1:0] boot_addr_i,
    input  logic [CVA6Cfg.XLEN-1:0] hart_id_i,
    input  logic [1:0]              irq_i,
    input  logic                    ipi_i,
    input  logic                    time_irq_i,
    input  logic                    debug_req_i,
    output rvfi_probes_t            rvfi_probes_o,
    output cvxif_req_t              cvxif_req_o,
    input  cvxif_resp_t             cvxif_resp_i,

    output logic                    icache_enable_o,
    output logic                    icache_flush_o,
    input  logic                    icache_miss_i,
    output ypb_fetch_req_t          ypb_fetch_req_o,
    input  ypb_fetch_rsp_t          ypb_fetch_rsp_i,

    output logic                    dcache_enable_o,
    output logic                    dcache_flush_o,
    input  logic                    dcache_flush_ack_i,
    input  logic                    dcache_miss_i,
    input  logic                    dcache_wbuffer_empty_i,
    input  logic                    dcache_wbuffer_not_ni_i,
    output logic                    dcache_scrub_enable_o,
    output logic [5:0]              dcache_scrub_period_o,
    input  logic                    dcache_scrub_cycle_i,
    input  logic                    dcache_dat_cor_err_i,
    input  logic                    dcache_dat_unc_err_i,
    input  logic                    dcache_dir_cor_err_i,
    input  logic                    dcache_dir_unc_err_i,
    output ypb_load_req_t           ypb_load_req_o,
    input  ypb_load_rsp_t           ypb_load_rsp_i,
    output ypb_store_req_t          ypb_store_req_o,
    input  ypb_store_rsp_t          ypb_store_rsp_i,
    output ypb_amo_req_t            ypb_amo_req_o,
    input  ypb_amo_rsp_t            ypb_amo_rsp_i,
    output ypb_mmu_ptw_req_t        ypb_mmu_ptw_req_o,
    input  ypb_mmu_ptw_rsp_t        ypb_mmu_ptw_rsp_i,
    output ypb_zcmt_req_t           ypb_zcmt_req_o,
    input  ypb_zcmt_rsp_t           ypb_zcmt_rsp_i
);

    `CVA6_CFG_CHECK(ras_depth, CVA6Cfg.RASDepth > 0, "RASDepth must be at least 1")
    `CVA6_CFG_CHECK(btb_entries, (CVA6Cfg.BTBEntries & (CVA6Cfg.BTBEntries - 1)) == 0,
                    "BTBEntries must be 0 or a power of two")
    `CVA6_CFG_CHECK(bht_entries, (CVA6Cfg.BHTEntries & (CVA6Cfg.BHTEntries - 1)) == 0,
                    "BHTEntries must be 0 or a power of two")
    `CVA6_CFG_CHECK(nr_nonidempotent_rules, CVA6Cfg.NrNonIdempotentRules <= config_pkg::NrMaxRules,
                    "NrNonIdempotentRules must be at most NrMaxRules")
    `CVA6_CFG_CHECK(nr_execute_region_rules, CVA6Cfg.NrExecuteRegionRules <= config_pkg::NrMaxRules,
                    "NrExecuteRegionRules must be at most NrMaxRules")
    `CVA6_CFG_CHECK(nr_cached_region_rules, CVA6Cfg.NrCachedRegionRules <= config_pkg::NrMaxRules,
                    "NrCachedRegionRules must be at most NrMaxRules")
    `CVA6_CFG_CHECK(nr_bufferable_region_rules,
                    CVA6Cfg.NrBufferableRegionRules <= config_pkg::NrMaxRules,
                    "NrBufferableRegionRules must be at most NrMaxRules")
    for (genvar k = 0; k < CVA6Cfg.NrCachedRegionRules; k++) begin : gen_cached_region
        localparam bit Bufferable = config_pkg::is_region_inside_bufferable_regions(
            CVA6Cfg, CVA6Cfg.CachedRegionAddrBase[k], CVA6Cfg.CachedRegionLength[k]
        );
        `CVA6_CFG_CHECK(write_back_bufferable,
                        CVA6Cfg.CacheWritePolicy != config_pkg::CACHE_WB || Bufferable,
                        "A write-back only data cache needs every cacheable region bufferable")
    end
    `CVA6_CFG_CHECK(nr_pmp_entries, CVA6Cfg.NrPMPEntries <= 64, "NrPMPEntries must be at most 64")
    `CVA6_CFG_CHECK(fetch_width, CVA6Cfg.FETCH_WIDTH == 32 || CVA6Cfg.FETCH_WIDTH == 64,
                    "The fetch width must be 32 or 64 bits")
    `CVA6_CFG_CHECK(rvs_software_interrupt, !CVA6Cfg.RVS || CVA6Cfg.SoftwareInterruptEn,
                    "Supervisor mode (RVS) needs SoftwareInterruptEn")
    `CVA6_CFG_CHECK(rvh_software_interrupt, !CVA6Cfg.RVH || CVA6Cfg.SoftwareInterruptEn,
                    "The hypervisor extension (RVH) needs SoftwareInterruptEn")
    `CVA6_CFG_CHECK(zcmt_mmu, !(CVA6Cfg.RVZCMT && CVA6Cfg.MmuPresent),
                    "Zcmt (RVZCMT) is not supported with an MMU")
    `CVA6_CFG_CHECK(zcmp_zcd, !(CVA6Cfg.RVZCMP && CVA6Cfg.RVC && CVA6Cfg.RVD),
                    "Zcmp (RVZCMP) is not supported with C and D (Zcd)")
    `CVA6_CFG_CHECK(big_endian_amo, !(CVA6Cfg.BigEndianEn && CVA6Cfg.RVA),
                    "Big endian with atomic memory operations (RVA) is not supported")
    `CVA6_CFG_CHECK(fp_needs_f,
                    CVA6Cfg.RVF || !(CVA6Cfg.RVD || CVA6Cfg.XF16 || CVA6Cfg.XF16ALT || CVA6Cfg.XF8),
                    "D, XF16, XF16ALT and XF8 need F (RVF)")
    `CVA6_CFG_CHECK(smallfloat_rv64,
                    !((CVA6Cfg.XF16 || CVA6Cfg.XF16ALT || CVA6Cfg.XF8) && CVA6Cfg.IS_XLEN32),
                    "XF16, XF16ALT and XF8 are only supported on RV64")
    `CVA6_CFG_CHECK(flen_xlen, !CVA6Cfg.FpPresent || CVA6Cfg.FLen == CVA6Cfg.XLEN,
                    "The floating-point extensions need FLEN == XLEN: F on RV32, F and D on RV64")
    `CVA6_CFG_CHECK(rvh_rv64, !(CVA6Cfg.RVH && CVA6Cfg.IS_XLEN32),
                    "The hypervisor extension (RVH) is only supported on RV64")
    `CVA6_CFG_CHECK(rvv_cvxif, !CVA6Cfg.RVV || CVA6Cfg.CvxifEn,
                    "The vector extension (RVV) needs a CV-X-IF coprocessor (CvxifEn)")

    cva6_pipeline #(
        .CVA6Cfg            (CVA6Cfg),
        .rvfi_probes_t      (rvfi_probes_t),
        .ypb_fetch_req_t    (ypb_fetch_req_t),
        .ypb_fetch_rsp_t    (ypb_fetch_rsp_t),
        .ypb_store_req_t    (ypb_store_req_t),
        .ypb_store_rsp_t    (ypb_store_rsp_t),
        .ypb_amo_req_t      (ypb_amo_req_t),
        .ypb_amo_rsp_t      (ypb_amo_rsp_t),
        .ypb_load_req_t     (ypb_load_req_t),
        .ypb_load_rsp_t     (ypb_load_rsp_t),
        .ypb_mmu_ptw_req_t  (ypb_mmu_ptw_req_t),
        .ypb_mmu_ptw_rsp_t  (ypb_mmu_ptw_rsp_t),
        .ypb_zcmt_req_t     (ypb_zcmt_req_t),
        .ypb_zcmt_rsp_t     (ypb_zcmt_rsp_t),
        .readregflags_t     (readregflags_t),
        .writeregflags_t    (writeregflags_t),
        .id_t               (id_t),
        .hartid_t           (hartid_t),
        .x_compressed_req_t (x_compressed_req_t),
        .x_compressed_resp_t(x_compressed_resp_t),
        .x_issue_req_t      (x_issue_req_t),
        .x_issue_resp_t     (x_issue_resp_t),
        .x_register_t       (x_register_t),
        .x_commit_t         (x_commit_t),
        .x_result_t         (x_result_t),
        .cvxif_req_t        (cvxif_req_t),
        .cvxif_resp_t       (cvxif_resp_t)
    ) cva6_pipeline_i (
        .clk_i                  (clk_i),
        .rst_ni                 (rst_ni),
        .boot_addr_i            (boot_addr_i),
        .hart_id_i              (hart_id_i),
        .irq_i                  (irq_i),
        .ipi_i                  (ipi_i),
        .time_irq_i             (time_irq_i),
        .debug_req_i            (debug_req_i),
        .rvfi_probes_o          (rvfi_probes_o),
        .cvxif_req_o            (cvxif_req_o),
        .cvxif_resp_i           (cvxif_resp_i),
        .icache_enable_o        (icache_enable_o),
        .icache_flush_o         (icache_flush_o),
        .icache_miss_i          (icache_miss_i),
        .ypb_fetch_req_o        (ypb_fetch_req_o),
        .ypb_fetch_rsp_i        (ypb_fetch_rsp_i),
        .dcache_enable_o        (dcache_enable_o),
        .dcache_flush_o         (dcache_flush_o),
        .dcache_flush_ack_i     (dcache_flush_ack_i),
        .dcache_miss_i          (dcache_miss_i),
        .dcache_wbuffer_empty_i (dcache_wbuffer_empty_i),
        .dcache_wbuffer_not_ni_i(dcache_wbuffer_not_ni_i),
        .dcache_scrub_enable_o  (dcache_scrub_enable_o),
        .dcache_scrub_period_o  (dcache_scrub_period_o),
        .dcache_scrub_cycle_i   (dcache_scrub_cycle_i),
        .dcache_dat_cor_err_i   (dcache_dat_cor_err_i),
        .dcache_dat_unc_err_i   (dcache_dat_unc_err_i),
        .dcache_dir_cor_err_i   (dcache_dir_cor_err_i),
        .dcache_dir_unc_err_i   (dcache_dir_unc_err_i),
        .ypb_load_req_o         (ypb_load_req_o),
        .ypb_load_rsp_i         (ypb_load_rsp_i),
        .ypb_store_req_o        (ypb_store_req_o),
        .ypb_store_rsp_i        (ypb_store_rsp_i),
        .ypb_amo_req_o          (ypb_amo_req_o),
        .ypb_amo_rsp_i          (ypb_amo_rsp_i),
        .ypb_mmu_ptw_req_o      (ypb_mmu_ptw_req_o),
        .ypb_mmu_ptw_rsp_i      (ypb_mmu_ptw_rsp_i),
        .ypb_zcmt_req_o         (ypb_zcmt_req_o),
        .ypb_zcmt_rsp_i         (ypb_zcmt_rsp_i),
        .dcls_from_common_i     ('0),
        .dcls_to_common_o       ()
    );

endmodule
