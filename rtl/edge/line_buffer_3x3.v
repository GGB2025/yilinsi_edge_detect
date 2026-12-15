`include "edge_params.vh"

// Streaming 3x3 window with synchronous-read line memories. The coding style
// deliberately maps the two full-width pixel histories into Ti60 RAM blocks.
module line_buffer_3x3 #(
    parameter DW = `PIXEL_BITS,
    parameter WIDTH = `IMG_WIDTH,
    parameter INPUT_BORDER = 0,
    parameter EXTERNAL_HISTORY = 0, DYNAMIC_BORDER=0
)(
    input wire clk, input wire rst_n, input wire de,
    input wire [DW-1:0] din,
    input wire [15:0] x_in, input wire [15:0] y_in,input wire extra_guard,
    output reg [DW-1:0] w00, w01, w02,
    output reg [DW-1:0] w10, w11, w12,
    output reg [DW-1:0] w20, w21, w22,
    output reg win_valid,
    output reg [15:0] win_x, output reg [15:0] win_y,
    output wire hist_re,hist_we,output wire [15:0] hist_ra,hist_wa,
    output wire [2*DW-1:0] hist_wdata,input wire [2*DW-1:0] hist_rdata
);
    wire [15:0] border=INPUT_BORDER+(DYNAMIC_BORDER && extra_guard ? 1:0);
    localparam ADDR_BITS = $clog2(WIDTH);
    reg [DW-1:0] din_d;
    reg [15:0] x_d,y_d;
    reg de_d;
    wire [DW-1:0] rd_l1,rd_l2;
    reg [DW-1:0] t1,t2,m1,m2,b1,b2;
    assign hist_re=de;assign hist_ra=x_in;
    assign hist_we=de_d;assign hist_wa=x_d;
    assign hist_wdata={rd_l1,din_d};
    generate if(EXTERNAL_HISTORY)begin: external_rows
      assign {rd_l2,rd_l1}=hist_rdata;
    end else begin: internal_rows
      reg [DW-1:0] line_1[0:WIDTH-1],line_2[0:WIDTH-1];
      reg [DW-1:0] a,b;
      always @(posedge clk)begin
        if(de)begin a<=line_1[x_in[ADDR_BITS-1:0]];b<=line_2[x_in[ADDR_BITS-1:0]];end
        if(de_d)begin line_1[x_d[ADDR_BITS-1:0]]<=din_d;line_2[x_d[ADDR_BITS-1:0]]<=rd_l1;end
      end
      assign rd_l1=a;assign rd_l2=b;
    end endgenerate
    always @(posedge clk)if(de)begin din_d<=din;x_d<=x_in;y_d<=y_in;end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            de_d <= 0;
            t1<=0; t2<=0; m1<=0; m2<=0; b1<=0; b2<=0;
            w00<=0; w01<=0; w02<=0; w10<=0; w11<=0; w12<=0;
            w20<=0; w21<=0; w22<=0;
            win_valid<=0; win_x<=0; win_y<=0;
        end else begin
            de_d <= de;
            win_valid <= 0;
            if (de_d) begin
                w00<=t2; w01<=t1; w02<=rd_l2;
                w10<=m2; w11<=m1; w12<=rd_l1;
                w20<=b2; w21<=b1; w22<=din_d;
                t2<=t1; t1<=rd_l2;
                m2<=m1; m1<=rd_l1;
                b2<=b1; b1<=din_d;
                if (x_d >= border+2 && y_d >= border+2 && x_d < WIDTH-border) begin
                    win_valid <= 1;
                    win_x <= x_d - 1'b1;
                    win_y <= y_d - 1'b1;
                end
            end
        end
    end
endmodule
