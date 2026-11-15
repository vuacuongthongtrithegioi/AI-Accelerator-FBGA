`timescale 1ns/1ps

module tb_calc_psum_unit;
    localparam PW = 48, DEPTH = 256, AW = 8, NB = 3;
    localparam GAP = 60;                     

    reg clk = 1'b0, reset = 1'b1, start = 1'b0;
    always #5 clk = ~clk;

    reg [2:0] lane_count;
    reg signed [599:0] IFM0, IFM1, IFM2, IFM3, IFM4;
    reg signed [599:0] WGT0, WGT1, WGT2, WGT3, WGT4;
    reg          first_ch, last_ch;
    reg [AW-1:0] psum_base;
    reg [2:0]    win_valid;

    wire [5:0] cycle_out;
    wire       done;
    wire signed [PW-1:0] ps1_out, ps2_out, ps3_out, ps4_out, ps5_out;
    wire ps1_valid, ps2_valid, ps3_valid, ps4_valid, ps5_valid;
    wire [AW-1:0] ps1_addr, ps2_addr, ps3_addr, ps4_addr, ps5_addr;

    calc_psum_unit #(.PW(PW), .DEPTH(DEPTH), .AW(AW)) dut (
        .clk(clk), .reset(reset), .start(start), .lane_count(lane_count),
        .IFM0(IFM0), .IFM1(IFM1), .IFM2(IFM2), .IFM3(IFM3), .IFM4(IFM4),
        .WGT0(WGT0), .WGT1(WGT1), .WGT2(WGT2), .WGT3(WGT3), .WGT4(WGT4),
        .first_ch(first_ch), .last_ch(last_ch),
        .psum_base(psum_base), .win_valid(win_valid),
        .cycle_out(cycle_out), .done(done),
        .ps1_out(ps1_out), .ps2_out(ps2_out), .ps3_out(ps3_out), .ps4_out(ps4_out), .ps5_out(ps5_out),
        .ps1_valid(ps1_valid), .ps2_valid(ps2_valid), .ps3_valid(ps3_valid),
        .ps4_valid(ps4_valid), .ps5_valid(ps5_valid),
        .ps1_addr(ps1_addr), .ps2_addr(ps2_addr), .ps3_addr(ps3_addr),
        .ps4_addr(ps4_addr), .ps5_addr(ps5_addr));

    wire [4:0]             ps_valid  = {ps5_valid, ps4_valid, ps3_valid, ps2_valid, ps1_valid};
    wire signed [5*PW-1:0] ps_data   = {ps5_out, ps4_out, ps3_out, ps2_out, ps1_out};
    wire [5*AW-1:0]        ps_addr   = {ps5_addr, ps4_addr, ps3_addr, ps2_addr, ps1_addr};

    wire [4:0]             col_valid = {dut.col5_valid, dut.col4_valid, dut.col3_valid,
                                        dut.col2_valid, dut.col1_valid};
    wire signed [5*48-1:0] col_data  = {dut.col5_out, dut.col4_out, dut.col3_out,
                                        dut.col2_out, dut.col1_out};

    reg [AW-1:0] b_base  [0:NB-1];
    reg [2:0]    b_wv    [0:NB-1];
    reg [2:0]    b_lanes [0:NB-1];           

    reg signed [47:0] refv [0:NB*25-1];       

    integer errors, nch;
    integer cc [0:4];                          
    integer oc [0:4];                          
    reg     check_en, counting;
    integer cur_b, cur_ch, tcyc, t_done, t_lastcol;
    reg     prev_done;

    always @(negedge clk) begin : mon
        integer m, idx;
        tcyc = tcyc + 1;
        if (counting) begin
            if (done && !prev_done && t_done < 0) t_done = tcyc;
            prev_done = done;
            for (m = 0; m < 5; m = m + 1) begin
                if (col_valid[m]) begin
                    if (cc[m] < 5 && cc[m] < b_wv[cur_b]) begin
                        idx = (cur_b*5 + m)*5 + cc[m];
                        refv[idx] = (cur_ch == 0) ? col_data[48*m +: 48]
                                                  : refv[idx] + col_data[48*m +: 48];
                    end
                    cc[m] = cc[m] + 1;
                    t_lastcol = tcyc;
                end
                if (ps_valid[m]) begin
                    if (!check_en) begin
                        errors = errors + 1;
                        $display("ERR  ps_valid ngoai kenh cuoi: lane %0d t=%0t", m+1, $time);
                    end else begin
                        if (oc[m] < 5) begin
                            idx = (cur_b*5 + m)*5 + oc[m];
                            if (ps_data[PW*m +: PW] !== refv[idx]) begin
                                errors = errors + 1;
                                $display("ERR  data batch %0d lane %0d win %0d: got %0d exp %0d",
                                         cur_b, m+1, oc[m],
                                         $signed(ps_data[PW*m +: PW]), refv[idx]);
                            end
                            if (ps_addr[AW*m +: AW] !== (b_base[cur_b] + oc[m])) begin
                                errors = errors + 1;
                                $display("ERR  addr batch %0d lane %0d win %0d: got %0d exp %0d",
                                         cur_b, m+1, oc[m],
                                         ps_addr[AW*m +: AW], b_base[cur_b] + oc[m]);
                            end
                        end
                        oc[m] = oc[m] + 1;
                    end
                end
            end
        end
    end

    task fill(output reg signed [599:0] v);
        integer t;
        reg signed [23:0] e;
        begin
            for (t = 0; t < 25; t = t + 1) begin
                e = $random % 65536;
                v[24*t +: 24] = e;
            end
        end
    endtask

    task run_pass(input integer ch, input integer bt, input integer verbose);
        integer k, expc, expo;
        begin
            cur_ch = ch; cur_b = bt;
            fill(IFM0); fill(IFM1); fill(IFM2); fill(IFM3); fill(IFM4);
            fill(WGT0); fill(WGT1); fill(WGT2); fill(WGT3); fill(WGT4);
            lane_count = b_lanes[bt];
            first_ch   = (ch == 0);
            last_ch    = (ch == nch - 1);
            psum_base  = b_base[bt];
            win_valid  = b_wv[bt];
            check_en   = last_ch;
            for (k = 0; k < 5; k = k + 1) begin cc[k] = 0; oc[k] = 0; end
            t_done = -1; t_lastcol = -1; tcyc = 0; prev_done = 1'b0; counting = 1'b1;

            @(negedge clk); start = 1'b1;
            @(negedge clk);
            start = 1'b0;
            first_ch  = ~first_ch;
            last_ch   = ~last_ch;
            psum_base = 8'hFF;
            win_valid = 3'd0;

            repeat (GAP) @(negedge clk);
            counting = 1'b0;

            for (k = 0; k < 5; k = k + 1) begin
                expc = (k < b_lanes[bt]) ? 5 : 0;
                expo = check_en ? ((k < b_lanes[bt]) ? b_wv[bt] : 0) : 0;
                if (cc[k] != expc) begin
                    errors = errors + 1;
                    $display("ERR  so lan col_valid kenh %0d batch %0d lane %0d: got %0d exp %0d",
                             ch, bt, k+1, cc[k], expc);
                end
                if (oc[k] != expo) begin
                    errors = errors + 1;
                    $display("ERR  so lan ps_valid  kenh %0d batch %0d lane %0d: got %0d exp %0d",
                             ch, bt, k+1, oc[k], expo);
                end
            end
            if (verbose)
                $display("INFO: sau start %0d chu ky: done len luc %0d, col_valid cuoi cung luc %0d",
                         tcyc, t_done, t_lastcol);
        end
    endtask

    task run_round(input integer n_channels, input integer verbose);
        integer c, b;
        begin
            nch = n_channels;
            for (c = 0; c < nch; c = c + 1)
                for (b = 0; b < NB; b = b + 1)
                    run_pass(c, b, verbose && (c == 0) && (b == 0));
        end
    endtask

    initial begin
        errors = 0; nch = 3; check_en = 0; counting = 0; cur_b = 0; cur_ch = 0;
        tcyc = 0; t_done = -1; t_lastcol = -1; prev_done = 0;
        lane_count = 3'd5; first_ch = 0; last_ch = 0; psum_base = 0; win_valid = 3'd5;
        IFM0 = 0; IFM1 = 0; IFM2 = 0; IFM3 = 0; IFM4 = 0;
        WGT0 = 0; WGT1 = 0; WGT2 = 0; WGT3 = 0; WGT4 = 0;

        b_base[0] = 0;   b_wv[0] = 5; b_lanes[0] = 3'd5;
        b_base[1] = 5;   b_wv[1] = 3; b_lanes[1] = 3'd5;
        b_base[2] = 100; b_wv[2] = 5; b_lanes[2] = 3'd1;

        repeat (5) @(negedge clk);
        reset = 1'b0;
        repeat (3) @(negedge clk);

        $display("Vong 1: 3 kenh");                       run_round(3, 1);
        $display("Vong 2: 3 kenh, du lieu moi");          run_round(3, 0);
        $display("Vong 3: 1 kenh (first_ch = last_ch)");  run_round(1, 0);

        repeat (5) @(negedge clk);
        if (errors == 0) $display("PASS: calc_psum_unit dung");
        else             $display("FAIL: %0d loi", errors);
        $finish;
    end

    initial begin
        #50000000;
        $display("FAIL: timeout");
        $finish;
    end
endmodule
