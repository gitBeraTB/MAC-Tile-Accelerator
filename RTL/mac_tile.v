`timescale 1ns / 1ps

module mac_tile #(
    parameter MAC_no = 1, // "integer" kelimesini kaldırdım, daha güvenli
    parameter DATA_W = 8,
    parameter ACCUM_WIDTH = 20
  )(
    input  wire start,
    input  wire clk,
    input  wire rst,
    
    
    input  wire signed [DATA_W*32-1:0] w_array,
    input  wire signed [DATA_W*8-1:0]  x_array,
    

    output reg  done,
    output reg  signed [DATA_W-1:0] Y_0,
    output reg  signed [DATA_W-1:0] Y_1,
    output reg  signed [DATA_W-1:0] Y_2,
    output reg  signed [DATA_W-1:0] Y_3
  );

  // --- Unpacking Inputs ---
  wire signed [DATA_W-1:0] x [0:7];
  wire signed [DATA_W-1:0] w [0:3][0:7];

  genvar i, j;
  generate
    for (i = 0; i < 8; i = i + 1)
    begin : unpack_x
      assign x[i] = x_array[(i+1)*DATA_W-1 : i*DATA_W];
    end
    for (j = 0; j < 4; j = j + 1)
    begin : unpack_w_rows
      for (i = 0; i < 8; i = i + 1)
      begin : unpack_w_cols
        assign w[j][i] = w_array[((j*8)+i+1)*DATA_W-1 : ((j*8)+i)*DATA_W];
      end
    end
  endgenerate

  // --- Internal Signals ---
  reg [5:0] count;
  reg [1:0] state;

  localparam S_IDLE    = 2'b00;
  localparam S_PROCESS = 2'b01;
  localparam S_DONE    = 2'b10;

  reg signed [ACCUM_WIDTH-1:0] acc [0:1]; // Max 2 MACs needed
  reg signed [ACCUM_WIDTH-1:0] y_temp [0:3];

  // --- Helper Logic for Dual MAC ---
  // Bu mantığı always bloğundan çıkardık (Verilog-2001 uyumu için)
  wire [1:0] current_group;
  assign current_group = (count >= 6'd8) ? 2'd1 : 2'd0;

  integer k;

  // --- Control Logic (FSM) ---
  always @(posedge clk or posedge rst)
  begin
    if (rst)
    begin
      state <= S_IDLE;
      count <= 0;
      done  <= 0;
      Y_0 <= 0;
      Y_1 <= 0;
      Y_2 <= 0;
      Y_3 <= 0;
      for (k=0; k<4; k=k+1)
        y_temp[k] <= 0;
      acc[0] <= 0;
      acc[1] <= 0;
    end
    else
    begin
      case (state)
        S_IDLE:
        begin
          done <= 0;
          if (start)
          begin
            state <=  S_PROCESS;
            count <= 0;
            acc[0] <= 0;
            acc[1] <= 0;
          end
        end

        S_PROCESS:
        begin
          count <= count + 1;

          // --- NUM_MACS = 1 (BASELINE) ---
          if (MAC_no == 1)
          begin
            if (count < 32)
            begin
              // count[5:3] -> Row Index (0..3)
              // count[2:0] -> Col Index (0..7)
              acc[0] <= acc[0] + (x[count[2:0]] * w[count[5:3]][count[2:0]]);

              // Row bitimi (Her 8. cycle'da)
              if (count[2:0] == 3'd7)
              begin
                y_temp[count[5:3]] <= acc[0] + (x[count[2:0]] * w[count[5:3]][count[2:0]]);
                acc[0] <= 0;
              end
            end
            if (count == 31)
              state <= S_DONE;
          end

          // --- NUM_MACS = 2 (ENHANCED) ---
          else
          begin
            if (count < 16)
            begin
              // Parallel Operation
              // MAC 0 -> Row 0 or 2
              // MAC 1 -> Row 1 or 3

              acc[0] <= acc[0] + (x[count[2:0]] * w[current_group*2][count[2:0]]);
              acc[1] <= acc[1] + (x[count[2:0]] * w[current_group*2 + 1][count[2:0]]);

              if (count[2:0] == 3'd7)
              begin
                y_temp[current_group*2]     <= acc[0] + (x[count[2:0]] * w[current_group*2][count[2:0]]);
                y_temp[current_group*2 + 1] <= acc[1] + (x[count[2:0]] * w[current_group*2 + 1][count[2:0]]);
                acc[0] <= 0;
                acc[1] <= 0;
              end
            end
            if (count == 15)
              state <= S_DONE;
          end
        end

        S_DONE:
        begin
          done <= 1;
          // Truncation Q(Int).14 -> Q1.7 (Bits [14:7])
          Y_0 <= y_temp[0][14:7];
          Y_1 <= y_temp[1][14:7];
          Y_2 <= y_temp[2][14:7];
          Y_3 <= y_temp[3][14:7];
          state <= S_IDLE;
        end
      endcase
    end
  end

endmodule
