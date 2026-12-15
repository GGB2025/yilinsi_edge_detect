`ifndef GAUSSIAN3_STREAM_V
`define GAUSSIAN3_STREAM_V
module gaussian3_stream #(parameter WIDTH=1920,BORDER=2)(
 input wire clk,rst_n,in_valid,input wire [7:0] pixel,input wire [15:0] x,y,
 output reg valid,output reg [7:0] out_pixel,output reg [15:0] out_x,out_y
);
 wire [7:0] a,b,c,d,e,f,g,h,i;wire v;wire [15:0] xx,yy;
 line_buffer_3x3 #(.DW(8),.WIDTH(WIDTH),.INPUT_BORDER(BORDER)) window_(
  .clk(clk),.rst_n(rst_n),.de(in_valid),.din(pixel),.x_in(x),.y_in(y),
  .w00(a),.w01(b),.w02(c),.w10(d),.w11(e),.w12(f),.w20(g),.w21(h),.w22(i),
  .win_valid(v),.win_x(xx),.win_y(yy));
 reg [9:0] row0,row1,row2;reg v1;reg [15:0] x1,y1;
 wire [11:0] sum={2'b0,row0}+{1'b0,row1,1'b0}+{2'b0,row2};
 always @(posedge clk)begin
  row0<={2'b0,a}+{1'b0,b,1'b0}+{2'b0,c};row1<={2'b0,d}+{1'b0,e,1'b0}+{2'b0,f};row2<={2'b0,g}+{1'b0,h,1'b0}+{2'b0,i};
  x1<=xx;y1<=yy;out_x<=x1;out_y<=y1;out_pixel<=(sum+8)>>4;
 end
 always @(posedge clk or negedge rst_n)if(!rst_n)begin v1<=0;valid<=0;end else begin v1<=v;valid<=v1;end
endmodule
`endif
