`timescale 1ns/1ps

module psum_bank #(
    parameter PW    = 48,      
    parameter DEPTH = 2048,    
    parameter AW    = 11      
)(
    input  wire                  clk,
    input  wire                  reset,

    input  wire [AW-1:0]         base_addr,   
    input  wire [2:0]            win_valid,   
    input  wire                  first_ch,
    input  wire                  last_ch,

    input  wire                  in_valid,    
    input  wire signed [47:0]    din,         

    output reg                   out_valid,   
    output reg  [AW-1:0]         out_addr,   
    output reg  signed [PW-1:0]  out_data
);
    (* ram_style = "block" *) reg signed [PW-1:0] mem [0:DEPTH-1];

    reg  [2:0]    i;
    wire          vin     = in_valid && (i < win_valid);
    wire [AW-1:0] rd_addr = base_addr + i;

    reg                 v0, f0, l0;
    reg  [AW-1:0]       a0;
    reg  signed [47:0]  d0;
    reg  signed [PW-1:0] rdata;

    wire signed [PW-1:0] d0_ext = d0;                       
    wire signed [PW-1:0] sum    = f0 ? d0_ext : (rdata + d0_ext);

    always @(posedge clk) begin
        if (reset) begin
            i         <= 3'd0;
            v0        <= 1'b0;
            out_valid <= 1'b0;
        end else begin
            i         <= in_valid ? ((i == 3'd4) ? 3'd0 : i + 3'd1) : 3'd0;
            v0        <= vin;
            out_valid <= v0 & l0;
        end

        a0    <= rd_addr;
        d0    <= din;
        f0    <= first_ch;
        l0    <= last_ch;

        rdata <= mem[rd_addr];                
        if (v0 && !l0) mem[a0] <= sum;         

        out_addr <= a0;
        out_data <= sum;
    end
endmodule
