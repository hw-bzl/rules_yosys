`include "widths.svh"

module rom (
    input logic clk,
    input logic [`ADDR_WIDTH-1:0] addr,
    output logic [widths_pkg::DATA_WIDTH-1:0] data
);
    logic [widths_pkg::DATA_WIDTH-1:0] mem[2**`ADDR_WIDTH];

    initial $readmemh(`ROM_FILE, mem);

`ifdef WITH_OUTPUT_REG
    always_ff @(posedge clk) data <= mem[addr];
`else
    assign data = mem[addr];
`endif
endmodule
