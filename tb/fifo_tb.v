`timescale 1ns/1ps
module fifo_tb;
    localparam integer DATA_WIDTH = 8;
    localparam integer DEPTH      = 16;
    localparam integer ADDR_WIDTH = $clog2(DEPTH);
    reg clk, rst, wr_en, rd_en;
    reg [DATA_WIDTH-1:0] data_in;
    wire [DATA_WIDTH-1:0] data_out;
    wire full, empty;
    reg [DATA_WIDTH-1:0] ref_mem [0:DEPTH-1];
    reg [ADDR_WIDTH-1:0] ref_wr_ptr, ref_rd_ptr;
    integer ref_count, error_count, pass_count, i;
    reg [DATA_WIDTH-1:0] rand_data;
    reg rand_wr, rand_rd;
    sync_fifo #(.DATA_WIDTH(DATA_WIDTH), .DEPTH(DEPTH)) dut (
        .clk(clk), .rst(rst), .wr_en(wr_en), .rd_en(rd_en),
        .data_in(data_in), .data_out(data_out), .full(full), .empty(empty)
    );
    initial begin clk = 1'b0; forever #5 clk = ~clk; end
    task reset_dut;
        begin
            rst=1'b1; wr_en=1'b0; rd_en=1'b0; data_in={DATA_WIDTH{1'b0}};
            ref_wr_ptr={ADDR_WIDTH{1'b0}}; ref_rd_ptr={ADDR_WIDTH{1'b0}}; ref_count=0;
            repeat (2) @(posedge clk); #1;
            if (empty!==1'b1 || full!==1'b0 || data_out!=={DATA_WIDTH{1'b0}}) begin
                $display("[FAIL] Test 1 (Reset)"); error_count=error_count+1;
            end else begin
                $display("[PASS] Test 1 (Reset): empty=%b full=%b data_out=%0d", empty, full, data_out); pass_count=pass_count+1;
            end
            @(negedge clk); rst=1'b0;
        end
    endtask
    task step_fifo;
        input t_wr_en; input t_rd_en; input [DATA_WIDTH-1:0] t_data_in;
        reg do_wr, do_rd; reg [DATA_WIDTH-1:0] expected_data;
        begin
            do_wr = t_wr_en && (ref_count < DEPTH);
            do_rd = t_rd_en && (ref_count > 0);
            if (do_rd) expected_data = ref_mem[ref_rd_ptr]; else expected_data = {DATA_WIDTH{1'b0}};
            wr_en=t_wr_en; rd_en=t_rd_en; data_in=t_data_in;
            @(posedge clk); #1;
            if (do_rd) begin
                if (data_out!==expected_data) begin
                    $display("[FAIL] Read mismatch got=%0d expected=%0d", data_out, expected_data); error_count=error_count+1;
                end else pass_count=pass_count+1;
            end
            if (do_wr) begin
                ref_mem[ref_wr_ptr]=t_data_in;
                if (ref_wr_ptr==DEPTH-1) ref_wr_ptr={ADDR_WIDTH{1'b0}}; else ref_wr_ptr=ref_wr_ptr+1'b1;
            end
            if (do_rd) begin
                if (ref_rd_ptr==DEPTH-1) ref_rd_ptr={ADDR_WIDTH{1'b0}}; else ref_rd_ptr=ref_rd_ptr+1'b1;
            end
            case ({do_wr, do_rd})
                2'b10: ref_count=ref_count+1;
                2'b01: ref_count=ref_count-1;
                default: ref_count=ref_count;
            endcase
            if (full!==(ref_count==DEPTH)) begin $display("[FAIL] full mismatch"); error_count=error_count+1; end
            if (empty!==(ref_count==0)) begin $display("[FAIL] empty mismatch"); error_count=error_count+1; end
        end
    endtask
    initial begin
        $dumpfile("fifo_tb.vcd"); $dumpvars(0, fifo_tb);
        error_count=0; pass_count=0;
        $display("========================================");
        $display(" Starting Synchronous FIFO Verification ");
        $display("========================================");
        reset_dut();
        $display("--- Test 2: Basic Write/Read Order (10, 20, 30) ---");
        step_fifo(1'b1,1'b0,8'd10); step_fifo(1'b1,1'b0,8'd20); step_fifo(1'b1,1'b0,8'd30);
        step_fifo(1'b0,1'b1,8'd0); step_fifo(1'b0,1'b1,8'd0); step_fifo(1'b0,1'b1,8'd0);
        $display("[DONE] Test 2 complete.");
        $display("--- Test 3: Full & Overflow Protection ---");
        for (i=0;i<DEPTH;i=i+1) step_fifo(1'b1,1'b0,i[DATA_WIDTH-1:0]+8'd1);
        if (full!==1'b1) begin $display("[FAIL] Test 3: Expected full=1"); error_count=error_count+1; end
        else begin $display("[PASS] Test 3: FIFO is full after %0d writes.", DEPTH); pass_count=pass_count+1; end
        step_fifo(1'b1,1'b0,8'hFF);
        if (full===1'b1 && ref_count==DEPTH) begin $display("[PASS] Test 3: 17th write overflow blocked."); pass_count=pass_count+1; end
        else begin $display("[FAIL] Test 3: Overflow failed."); error_count=error_count+1; end
        $display("--- Test 4: Empty & Underflow Protection ---");
        for (i=0;i<DEPTH;i=i+1) step_fifo(1'b0,1'b1,8'd0);
        if (empty!==1'b1) begin $display("[FAIL] Test 4: Expected empty=1"); error_count=error_count+1; end
        else begin $display("[PASS] Test 4: FIFO is empty after draining."); pass_count=pass_count+1; end
        step_fifo(1'b0,1'b1,8'd0);
        if (empty===1'b1 && ref_count==0) begin $display("[PASS] Test 4: Empty read underflow blocked."); pass_count=pass_count+1; end
        else begin $display("[FAIL] Test 4: Underflow failed."); error_count=error_count+1; end
        $display("--- Test 5: Pre-load 50-59 & 20 Simultaneous R/W 100-119 ---");
        for (i=0;i<10;i=i+1) step_fifo(1'b1,1'b0,i+50);
        for (i=0;i<20;i=i+1) step_fifo(1'b1,1'b1,i+100);
        $display("[DONE] Test 5 complete.");
        $display("--- Test 6: Randomized Stress Test (200 cycles) ---");
        for (i=0;i<200;i=i+1) begin
            rand_wr=($random & 1); rand_rd=($random & 1); rand_data=$random;
            step_fifo(rand_wr, rand_rd, rand_data);
        end
        $display("[DONE] Test 6 complete.");
        $display("========================================");
        $display(" Total Checks Passed : %0d", pass_count);
        $display(" Total Errors        : %0d", error_count);
        if (error_count==0) $display("PASS: All tests passed"); else $display("FAIL: %0d errors", error_count);
        $display("========================================");
        $finish;
    end
endmodule
