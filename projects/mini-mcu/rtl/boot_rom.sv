// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   Boot ROM: a read-only memory of 64-bit words with a one-cycle read, as the
//   AXI-to-memory bridge in front of it expects. The testbench writes the boot
//   code of the software into mem; when INIT_FILE names a hex file, with one
//   word per line, the contents are read from it instead.
//
// Parameters:
//   NUM_WORDS - number of 64-bit words
//   INIT_FILE - hex file with the contents, or empty for none
// -----------------------------------------------------------------------------

`timescale 1 ns/1 ps

module boot_rom #(
    parameter int    NUM_WORDS = 512,
    parameter string INIT_FILE = ""
)(
    input  logic                         clk_i,
    input  logic                         req_i,
    input  logic [$clog2(NUM_WORDS)-1:0] addr_i,
    output logic [                 63:0] rdata_o
);

    logic [63:0] mem [0:NUM_WORDS-1];

    initial begin
        if (INIT_FILE != "") begin
            $readmemh(INIT_FILE, mem);
        end
    end

    always_ff @(posedge clk_i) begin
        if (req_i) begin
            rdata_o <= mem[addr_i];
        end
    end

endmodule
