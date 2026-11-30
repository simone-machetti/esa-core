// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.0
//
// Description:
//   Types of the ports of top_esa_core, and the built configuration they
//   depend on. CVA6Cfg is the configuration of top_esa_core_pkg with its
//   derived fields. The ypb types are the request and response of the six
//   memory buses between the pipeline and the caches: fetch, load, store,
//   atomics, page-table walk and Zcmt. The cvxif types are the CV-X-IF
//   coprocessor interface. rvfi_probes_t carries the probes a testbench
//   builds the RVFI trace from; it has its fields only when RVFI_ENABLE is
//   defined, and is two unused bits otherwise. The type declarations are the
//   macros of the CVA6 repository.
// -----------------------------------------------------------------------------

`include "rvfi_types.svh"
`include "cvxif_types.svh"
`include "ypb_types.svh"

package top_esa_core_types_pkg;

    localparam config_pkg::cva6_cfg_t CVA6Cfg =
        build_config_pkg::build_config(top_esa_core_pkg::cva6_cfg);

    typedef `RVFI_PROBES_INSTR_T(CVA6Cfg) rvfi_probes_instr_t;
    typedef `RVFI_PROBES_CSR_T(CVA6Cfg)   rvfi_probes_csr_t;

    typedef struct packed {
`ifdef RVFI_ENABLE
        rvfi_probes_csr_t   csr;
        rvfi_probes_instr_t instr;
`else
        logic csr;
        logic instr;
`endif
    } rvfi_probes_t;

    typedef `YPB_REQ_T(CVA6Cfg, CVA6Cfg.FETCH_WIDTH) ypb_fetch_req_t;
    typedef `YPB_RSP_T(CVA6Cfg, CVA6Cfg.FETCH_WIDTH) ypb_fetch_rsp_t;
    typedef `YPB_REQ_T(CVA6Cfg, CVA6Cfg.XLEN)        ypb_load_req_t;
    typedef `YPB_RSP_T(CVA6Cfg, CVA6Cfg.XLEN)        ypb_load_rsp_t;
    typedef `YPB_REQ_T(CVA6Cfg, CVA6Cfg.XLEN)        ypb_store_req_t;
    typedef `YPB_RSP_T(CVA6Cfg, CVA6Cfg.XLEN)        ypb_store_rsp_t;
    typedef `YPB_REQ_T(CVA6Cfg, CVA6Cfg.XLEN)        ypb_amo_req_t;
    typedef `YPB_RSP_T(CVA6Cfg, CVA6Cfg.XLEN)        ypb_amo_rsp_t;
    typedef `YPB_REQ_T(CVA6Cfg, CVA6Cfg.XLEN)        ypb_mmu_ptw_req_t;
    typedef `YPB_RSP_T(CVA6Cfg, CVA6Cfg.XLEN)        ypb_mmu_ptw_rsp_t;
    typedef `YPB_REQ_T(CVA6Cfg, CVA6Cfg.XLEN)        ypb_zcmt_req_t;
    typedef `YPB_RSP_T(CVA6Cfg, CVA6Cfg.XLEN)        ypb_zcmt_rsp_t;

    typedef `READREGFLAGS_T(CVA6Cfg)                                    readregflags_t;
    typedef `WRITEREGFLAGS_T(CVA6Cfg)                                   writeregflags_t;
    typedef `ID_T(CVA6Cfg)                                              id_t;
    typedef `HARTID_T(CVA6Cfg)                                          hartid_t;
    typedef `X_COMPRESSED_REQ_T(CVA6Cfg, hartid_t)                      x_compressed_req_t;
    typedef `X_COMPRESSED_RESP_T(CVA6Cfg)                               x_compressed_resp_t;
    typedef `X_ISSUE_REQ_T(CVA6Cfg, hartid_t, id_t)                     x_issue_req_t;
    typedef `X_ISSUE_RESP_T(CVA6Cfg, writeregflags_t, readregflags_t)   x_issue_resp_t;
    typedef `X_REGISTER_T(CVA6Cfg, hartid_t, id_t, readregflags_t)      x_register_t;
    typedef `X_COMMIT_T(CVA6Cfg, hartid_t, id_t)                        x_commit_t;
    typedef `X_RESULT_T(CVA6Cfg, hartid_t, id_t, writeregflags_t)       x_result_t;
    typedef `CVXIF_REQ_T(CVA6Cfg, x_compressed_req_t, x_issue_req_t, x_register_t, x_commit_t)
        cvxif_req_t;
    typedef `CVXIF_RESP_T(CVA6Cfg, x_compressed_resp_t, x_issue_resp_t, x_result_t)
        cvxif_resp_t;

endpackage
