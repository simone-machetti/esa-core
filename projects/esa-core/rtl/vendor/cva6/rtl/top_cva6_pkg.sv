// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.0
//
// Description:
//   Configuration of the CVA6 core. One package replaces the per-target
//   configuration packages of the CVA6 repository (Thales), from whose cv32a60x
//   target the values are taken: every field of the configuration is set here,
//   and holds the cv32a60x value unless one of the knobs below drives it. The
//   one other difference from cv32a60x is the CV-X-IF interface, off by
//   default. The fields are described where they are declared, in
//   config_pkg.sv; here they are grouped by topic: basics, technology,
//   pipeline, branch prediction, instruction-set extensions, CV-X-IF, privilege
//   and system, fixed addresses, debug and triggers, PMP, memory regions,
//   memory subsystem and caches, bus, MMU, lockstep. To switch another field
//   per run, add a knob for it.
//
//   The knobs are preprocessor defines, set on the tool command line
//   (-DXLEN=64). The packages of the core read CVA6ConfigXlen and
//   CVA6ConfigDataUserWidth from this package.
//
// Parameters:
//   XLEN       - width of the core: 32 (default) or 64
//   DUAL_ISSUE - 0 (default) single issue, 1 dual issue
//   CACHE      - 0 (default) no cache and OBI memory buses, 1 instruction and
//                data caches (HPDcache) on one AXI bus
//   FPU        - 0 (default) no FPU, 1 F at 32 bits and F and D at 64 bits
//   CVXIF      - 0 (default) CV-X-IF coprocessor interface off, 1 on
// -----------------------------------------------------------------------------

`ifndef XLEN
`define XLEN 32
`endif

`ifndef DUAL_ISSUE
`define DUAL_ISSUE 0
`endif

`ifndef CACHE
`define CACHE 0
`endif

`ifndef FPU
`define FPU 0
`endif

`ifndef CVXIF
`define CVXIF 0
`endif

package top_cva6_pkg;

    localparam CVA6ConfigXlen          = `XLEN;
    localparam CVA6ConfigDataUserWidth = `XLEN;
    localparam CVA6ConfigAxiIdWidth    = 5;
    localparam CVA6ConfigAxiAddrWidth  = 64;
    localparam CVA6ConfigAxiDataWidth  = 64;

    localparam config_pkg::cva6_user_cfg_t cva6_cfg = '{
        XLEN:                     unsigned'(`XLEN),
        VLEN:                     unsigned'(`XLEN),

        FpgaEn:                   bit'(0),
        FpgaAlteraEn:             bit'(0),
        TechnoCut:                bit'(1),

        SuperscalarEn:            bit'(`DUAL_ISSUE),
        ALUBypass:                bit'(0),
        NrCommitPorts:            unsigned'(1),
        NrScoreboardEntries:      unsigned'(`DUAL_ISSUE ? 8 : 4),
        NrLoadBufEntries:         unsigned'(2),
        NrLoadPipeRegs:           int'(0),
        NrStorePipeRegs:          int'(0),
        NrStoreInFlight:          unsigned'(0),
        MaxOutstandingStores:     unsigned'(7),

        BPType:                   config_pkg::BHT,
        BHTEntries:               unsigned'(32),
        BHTHist:                  unsigned'(3),
        BTBEntries:               unsigned'(0),
        RASDepth:                 unsigned'(2),

        RVA:                      bit'(0),
        RVB:                      bit'(1),
        RVC:                      bit'(1),
        RVZCB:                    bit'(1),
        RVZCMP:                   bit'(0),
        RVZCMT:                   bit'(0),
        RVZiCond:                 bit'(0),
        RVZiCbom:                 bit'(0),
        RVZicntr:                 bit'(0),
        RVZifencei:               bit'(1),
        RVZihpm:                  bit'(0),
        ZKN:                      bit'(0),
        RVV:                      bit'(0),
        RVH:                      bit'(0),
        BigEndianEn:              bit'(0),
        RVF:                      bit'(`FPU),
        RVD:                      bit'(`FPU && `XLEN == 64),
        XF16:                     bit'(0),
        XF16ALT:                  bit'(0),
        XF8:                      bit'(0),
        XFVec:                    bit'(0),

        CvxifEn:                  bit'(`CVXIF),
        CoproType:                config_pkg::COPRO_NONE,

        RVS:                      bit'(0),
        RVU:                      bit'(0),
        MmuPresent:               bit'(0),
        SoftwareInterruptEn:      bit'(0),
        PerfCounterEn:            bit'(0),
        TvalEn:                   bit'(0),
        DirectVecOnly:            bit'(1),

        HaltAddress:              64'h800,
        ExceptionAddress:         64'h808,
        DmBaseAddress:            64'h0,

        DebugEn:                  bit'(0),
        Sdtrig:                   bit'(0),
        SdtrigMcontrol6:          bit'(0),
        SdtrigMcontrol6ExecAddr:  bit'(0),
        SdtrigMcontrol6ExecData:  bit'(0),
        SdtrigMcontrol6Store:     bit'(0),
        SdtrigMcontrol6LoadAddr:  bit'(0),
        SdtrigMcontrol6LoadData:  bit'(0),
        SdtrigIcount:             bit'(0),
        SdtrigEtrigger:           bit'(0),
        SdtrigItrigger:           bit'(0),
        SdtrigNrTriggers:         int'(4),
        SdtrigTriggerChaining:    bit'(0),
        SdtrigSupportedActions:   2'b01,
        SdtrigSupportedMatch:     10'b00_0000_0001,
        SdtrigSupportTextra:      bit'(0),

        NrPMPEntries:             unsigned'(0),
        PMPCfgRstVal:             {64{64'h0}},
        PMPAddrRstVal:            {64{64'h0}},
        PMPEntryReadOnly:         64'd0,
        PMPNapotEn:               bit'(0),

        NrNonIdempotentRules:     unsigned'(0),
        NonIdempotentAddrBase:    1024'({64'b0, 64'b0}),
        NonIdempotentLength:      1024'({64'b0, 64'b0}),
        NrExecuteRegionRules:     unsigned'(0),
        ExecuteRegionAddrBase:    1024'({64'h8000_0000, 64'h1_0000, 64'h0}),
        ExecuteRegionLength:      1024'({64'h40000000, 64'h10000, 64'h1000}),
        NrCachedRegionRules:      unsigned'(1),
        CachedRegionAddrBase:     1024'({64'h8000_0000}),
        CachedRegionLength:       1024'({64'h40000000}),
        NrBufferableRegionRules:  unsigned'(0),
        BufferableRegionAddrBase: 1024'({64'b0}),
        BufferableRegionLength:   1024'({64'b0}),

        MemSubsystem:             `CACHE ? config_pkg::MEM_HPDCACHE_AXI : config_pkg::MEM_OBI,
        CacheWritePolicy:         config_pkg::CACHE_WT,
        IcacheByteSize:           unsigned'(`CACHE ? 16384 : 2048),
        IcacheSetAssoc:           unsigned'(`CACHE ? 4 : 2),
        IcacheLineWidth:          unsigned'(128),
        DcacheByteSize:           unsigned'(`CACHE ? 8192 : 2048),
        DcacheSetAssoc:           unsigned'(`CACHE ? 4 : 2),
        DcacheLineWidth:          unsigned'(128),
        DcacheIdWidth:            int'(`CACHE ? 3 : 1),
        DcacheFlushOnFence:       bit'(0),
        DcacheFlushOnFenceI:      bit'(0),
        DcacheInvalidateOnFlush:  bit'(0),
        DcacheEccEnable:          bit'(0),
        DcacheEccScrubberEnable:  bit'(0),
        WtDcacheWbufDepth:        int'(8),

        AxiAddrWidth:             unsigned'(CVA6ConfigAxiAddrWidth),
        AxiDataWidth:             unsigned'(CVA6ConfigAxiDataWidth),
        AxiIdWidth:               unsigned'(CVA6ConfigAxiIdWidth),
        AxiUserWidth:             unsigned'(CVA6ConfigDataUserWidth),
        AxiBurstWriteEn:          bit'(0),
        DataUserEn:               bit'(1),
        FetchUserEn:              bit'(1),
        FetchUserWidth:           unsigned'(`XLEN),

        InstrTlbEntries:          int'(2),
        DataTlbEntries:           int'(2),
        UseSharedTlb:             bit'(1),
        SharedTlbDepth:           int'(64),
        SvnapotEn:                bit'(0),

        DclsEn:                   bit'(0),
        DclsDelay:                unsigned'(1),
        DclsCommonRegfile:        bit'(0),
        DclsCommonBHT:            bit'(0)
    };

endpackage
