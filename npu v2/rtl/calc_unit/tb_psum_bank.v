`timescale 1ns/1ps

module tb_psum_bank;
    localparam PW = 48, DEPTH = 256, AW = 8, NB = 3;

    reg clk = 1'b0;
    reg reset = 1'b1;
    always #5 clk = ~clk;

    reg  [AW-1:0] base_addr;
    reg  [2:0]    win_valid;
    reg           first_ch, last_ch;
    reg  [4:0]    in_valid;
    reg  signed [5*48-1:0] din_flat;

    wire [4:0]             out_valid;
    wire [5*AW-1:0]        out_addr_flat;
    wire signed [5*PW-1:0] out_data_flat;

    genvar g;
    generate
        for (g = 0; g < 5; g = g + 1) begin : lane
            psum_bank #(.PW(PW), .DEPTH(DEPTH), .AW(AW)) dut (
                .clk(clk), .reset(reset),
                .base_addr(base_addr), .win_valid(win_valid),
                .first_ch(first_ch), .last_ch(last_ch),
                .in_valid(in_valid[g]), .din(din_flat[48*g +: 48]),
                .out_valid(out_valid[g]),
                .out_addr(out_addr_flat[AW*g +: AW]),
                .out_data(out_data_flat[PW*g +: PW]));
        end
    endgenerate

    reg [AW-1:0] b_base  [0:NB-1];
    reg [2:0]    b_wv    [0:NB-1];
    reg [4:0]    b_lanes [0:NB-1];

    reg signed [47:0] acc [0:NB*25-1];

    integer errors;
    integer nch;
    integer oc [0:4];
    reg     check_en;
    integer cur_b;

    always @(negedge clk) begin : mon
        integer m;
        for (m = 0; m < 5; m = m + 1) begin
            if (out_valid[m]) begin
                if (!check_en) begin
                    errors = errors + 1;
                    $display("ERR  out_valid ngoài kênh cuối: lane %0d t=%0t", m+1, $time);
                end else begin
                    if (oc[m] < 5) begin
                        if (out_data_flat[PW*m +: PW] !== acc[(cur_b*5+m)*5+oc[m]]) begin
                            errors = errors + 1;
                            $display("ERR  data  batch %0d lane %0d win %0d: got %0d exp %0d",
                                     cur_b, m+1, oc[m],
                                     $signed(out_data_flat[PW*m +: PW]),
                                     acc[(cur_b*5+m)*5+oc[m]]);
                        end
                        if (out_addr_flat[AW*m +: AW] !== (b_base[cur_b] + oc[m])) begin
                            errors = errors + 1;
                            $display("ERR  addr  batch %0d lane %0d win %0d: got %0d exp %0d",
                                     cur_b, m+1, oc[m],
                                     out_addr_flat[AW*m +: AW], b_base[cur_b] + oc[m]);
                        end
                    end
                    oc[m] = oc[m] + 1;
                end
            end
        end
    end

    // ---- một lượt chạy (một kênh, một batch) -----------------------------------
    task run_pass(input integer ch, input integer bt);
        integer t, k, w, idx, expct;
        reg signed [47:0] v;
        begin
            base_addr = b_base[bt];
            win_valid = b_wv[bt];
            first_ch  = (ch == 0);
            last_ch   = (ch == nch - 1);
            check_en  = last_ch;
            cur_b     = bt;
            for (k = 0; k < 5; k = k + 1) oc[k] = 0;

            for (t = 0; t < 50; t = t + 1) begin
                @(negedge clk);
                for (k = 0; k < 5; k = k + 1) begin
                    w = t - (25 + k);                       
                    if (b_lanes[bt][k] && w >= 0 && w < 5) begin
                        v = $random;                         
                        v = v * 64;                          
                        in_valid[k]           = 1'b1;
                        din_flat[48*k +: 48]  = v;
                        if (w < b_wv[bt]) begin
                            idx = (bt*5 + k)*5 + w;
                            acc[idx] = (ch == 0) ? v : acc[idx] + v;
                        end
                    end else begin
                        in_valid[k]          = 1'b0;
                        din_flat[48*k +: 48] = 48'sd0;
                    end
                end
            end

            if (last_ch) begin
                for (k = 0; k < 5; k = k + 1) begin
                    expct = b_lanes[bt][k] ? b_wv[bt] : 0;
                    if (oc[k] != expct) begin
                        errors = errors + 1;
                        $display("ERR  so luong out_valid batch %0d lane %0d: got %0d exp %0d",
                                 bt, k+1, oc[k], expct);
                    end
                end
            end
        end
    endtask

    task run_round(input integer n_channels);
        integer c, b;
        begin
            nch = n_channels;
            for (c = 0; c < nch; c = c + 1)
                for (b = 0; b < NB; b = b + 1)
                    run_pass(c, b);
        end
    endtask

    initial begin
        errors = 0; nch = 3; check_en = 0; cur_b = 0;
        in_valid = 5'b0; din_flat = 0; base_addr = 0; win_valid = 3'd5;
        first_ch = 0; last_ch = 0;

        b_base[0] = 0;   b_wv[0] = 5; b_lanes[0] = 5'b11111;
        b_base[1] = 5;   b_wv[1] = 3; b_lanes[1] = 5'b11111;
        b_base[2] = 100; b_wv[2] = 5; b_lanes[2] = 5'b00001;

        repeat (4) @(negedge clk);
        reset = 1'b0;
        repeat (2) @(negedge clk);

        $display("Vong 1: 3 kenh");            run_round(3);
        $display("Vong 2: 3 kenh, du lieu moi (kiem first_ch ghi de)"); run_round(3);
        $display("Vong 3: 1 kenh (first_ch = last_ch)"); run_round(1);

        repeat (5) @(negedge clk);
        if (errors == 0) $display("PASS: psum_bank dung");
        else             $display("FAIL: %0d loi", errors);
        $finish;
    end

    initial begin                       
        #5000000;
        $display("FAIL: timeout");
        $finish;
    end
endmodule
