`timescale 1ns / 1ps

module tb_mac_tile;

    // --- Parameters ---
    parameter MAC_no = 2; // İstersen 1 yapıp Single modu da deneyebilirsin
    parameter DATA_W = 8;
    parameter ACCUM_WIDTH = 20;

    // --- Signals ---
    reg clk;
    reg rst;
    reg start;
    
    // Arrays
    reg signed [DATA_W-1:0] x_array [0:7];
    reg signed [DATA_W-1:0] w_array [0:3][0:7];
    
    // Flattened Wires
    wire signed [DATA_W*8-1:0]  x_array;
    wire signed [DATA_W*32-1:0] w_array;
    
    wire done;
    wire signed [DATA_W-1:0] Y_0;
    wire signed [DATA_W-1:0] Y_1;
    wire signed [DATA_W-1:0] Y_2;
    wire signed [DATA_W-1:0] Y_3;

    // --- Flattening Logic ---
    genvar i, j;
    generate
        for (i = 0; i < 8; i = i + 1) begin : pack_x
            assign x_array[(i+1)*DATA_W-1 : i*DATA_W] = x_array[i];
        end
        for (j = 0; j < 4; j = j + 1) begin : pack_w_rows
            for (i = 0; i < 8; i = i + 1) begin : pack_w_cols
                assign w_array[((j*8)+i+1)*DATA_W-1 : ((j*8)+i)*DATA_W] = w_array[j][i];
            end
        end
    endgenerate

    // --- Instantiate DUT ---
    mac_tile #(
        .MAC_no(MAC_no),
        .DATA_W(DATA_W),
        .ACCUM_WIDTH(ACCUM_WIDTH)
    ) uut (
        .clk(clk),
        .rst(rst),
        .start(start),
        .x_array(x_array),
        .w_array(w_array),
        .done(done),
        .Y_0(Y_0),
        .Y_1(Y_1),
        .Y_2(Y_2),
        .Y_3(Y_3)
    );

    // --- Clock ---
    always #10 clk = ~clk; 

    // --- Test Process ---
    integer r, c;
    initial begin
        $dumpfile("mac_tile_wave.vcd");
        $dumpvars(0, tb_mac_tile);

        clk = 0;
        rst = 1;
        start = 0;
        
        // --- Data Initialization (Distinct Values) ---
        
        // Set inputs X to a fixed value (0x10 = decimal 16)
        for (c = 0; c < 8; c = c + 1) begin
            x_array[c] = 8'h10; 
        end
        
        // Set Weights W to different values for each row to get different outputs
        for (c = 0; c < 8; c = c + 1) begin
            w_array[0][c] = 8'h10; // Row 0 Weight: 16 -> Target ~16 (10 hex)
            w_array[1][c] = 8'h20; // Row 1 Weight: 32 -> Target ~32 (20 hex)
            w_array[2][c] = 8'h08; // Row 2 Weight: 8  -> Target ~8  (08 hex)
            w_array[3][c] = 8'h30; // Row 3 Weight: 48 -> Target ~48 (30 hex)
        end

        #100;
        rst = 0;
        #20;
        
        $display("Starting Computation...");
        start = 1;
        #20;
        start = 0;

        wait(done);
        #20;

        // Display Results
        $display("--------------------------------");
        $display("COMPUTATION RESULTS (Hex)");
        $display("--------------------------------");
        $display("Y0: %h (Expected: 10)", Y_0);
        $display("Y1: %h (Expected: 20)", Y_1);
        $display("Y2: %h (Expected: 08)", Y_2);
        $display("Y3: %h (Expected: 30)", Y_3);
        $display("--------------------------------");

        #50;
        $finish;
    end

endmodule