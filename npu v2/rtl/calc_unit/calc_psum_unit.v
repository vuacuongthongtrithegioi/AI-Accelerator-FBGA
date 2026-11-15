`timescale 1ns/1ps

module calc_psum_unit #(
    parameter PW    = 48,
    parameter DEPTH = 2048,
    parameter AW    = 11,
    parameter START_CYCLE_COL_1 = 25,
    parameter START_CYCLE_COL_2 = 26,
    parameter START_CYCLE_COL_3 = 27,
    parameter START_CYCLE_COL_4 = 28,
    parameter START_CYCLE_COL_5 = 29
)(
    input wire clk,
    input wire reset,
    input wire start,
    input wire [2:0] lane_count,

    input wire signed [599:0] IFM0, IFM1, IFM2, IFM3, IFM4,
    input wire signed [599:0] WGT0, WGT1, WGT2, WGT3, WGT4,

    input wire first_ch,
    input wire last_ch,
    input wire [AW-1:0] psum_base,    
    input wire [2:0]    win_valid,    

    output wire [5:0]    cycle_out,
    output wire          done,

    output wire signed [PW-1:0] ps1_out, ps2_out, ps3_out, ps4_out, ps5_out,
    output wire                 ps1_valid, ps2_valid, ps3_valid, ps4_valid, ps5_valid,
    output wire [AW-1:0]        ps1_addr, ps2_addr, ps3_addr, ps4_addr, ps5_addr
);
    reg          first_q, last_q;
    reg [AW-1:0] base_q;
    reg [2:0]    wv_q;
    always @(posedge clk) begin
        if (start) begin
            first_q <= first_ch;
            last_q  <= last_ch;
            base_q  <= psum_base;
            wv_q    <= win_valid;
        end
    end

    wire signed [47:0] col1_out, col2_out, col3_out, col4_out, col5_out;
    wire               col1_valid, col2_valid, col3_valid, col4_valid, col5_valid;

    calc_unit #(
        .START_CYCLE_COL_1(START_CYCLE_COL_1),
        .START_CYCLE_COL_2(START_CYCLE_COL_2),
        .START_CYCLE_COL_3(START_CYCLE_COL_3),
        .START_CYCLE_COL_4(START_CYCLE_COL_4),
        .START_CYCLE_COL_5(START_CYCLE_COL_5)
    ) u_calc (
        .clk(clk), .reset(reset), .start(start), .lane_count(lane_count),
        .IFM0(IFM0), .IFM1(IFM1), .IFM2(IFM2), .IFM3(IFM3), .IFM4(IFM4),
        .WGT0(WGT0), .WGT1(WGT1), .WGT2(WGT2), .WGT3(WGT3), .WGT4(WGT4),
        .cycle_out(cycle_out),
        .col1_out(col1_out), .col2_out(col2_out), .col3_out(col3_out),
        .col4_out(col4_out), .col5_out(col5_out),
        .col1_valid(col1_valid), .col2_valid(col2_valid), .col3_valid(col3_valid),
        .col4_valid(col4_valid), .col5_valid(col5_valid),
        .done(done)
    );

    psum_bank #(.PW(PW), .DEPTH(DEPTH), .AW(AW)) u_p1 (
        .clk(clk), .reset(reset), .base_addr(base_q), .win_valid(wv_q),
        .first_ch(first_q), .last_ch(last_q),
        .in_valid(col1_valid), .din(col1_out),
        .out_valid(ps1_valid), .out_addr(ps1_addr), .out_data(ps1_out));

    psum_bank #(.PW(PW), .DEPTH(DEPTH), .AW(AW)) u_p2 (
        .clk(clk), .reset(reset), .base_addr(base_q), .win_valid(wv_q),
        .first_ch(first_q), .last_ch(last_q),
        .in_valid(col2_valid), .din(col2_out),
        .out_valid(ps2_valid), .out_addr(ps2_addr), .out_data(ps2_out));

    psum_bank #(.PW(PW), .DEPTH(DEPTH), .AW(AW)) u_p3 (
        .clk(clk), .reset(reset), .base_addr(base_q), .win_valid(wv_q),
        .first_ch(first_q), .last_ch(last_q),
        .in_valid(col3_valid), .din(col3_out),
        .out_valid(ps3_valid), .out_addr(ps3_addr), .out_data(ps3_out));

    psum_bank #(.PW(PW), .DEPTH(DEPTH), .AW(AW)) u_p4 (
        .clk(clk), .reset(reset), .base_addr(base_q), .win_valid(wv_q),
        .first_ch(first_q), .last_ch(last_q),
        .in_valid(col4_valid), .din(col4_out),
        .out_valid(ps4_valid), .out_addr(ps4_addr), .out_data(ps4_out));

    psum_bank #(.PW(PW), .DEPTH(DEPTH), .AW(AW)) u_p5 (
        .clk(clk), .reset(reset), .base_addr(base_q), .win_valid(wv_q),
        .first_ch(first_q), .last_ch(last_q),
        .in_valid(col5_valid), .din(col5_out),
        .out_valid(ps5_valid), .out_addr(ps5_addr), .out_data(ps5_out));
endmodule
