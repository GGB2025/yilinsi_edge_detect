`ifndef CANNY_DIRECTION_NMS_V
`define CANNY_DIRECTION_NMS_V
// Eight subdivisions per 45 degrees. Interpolate neighbouring magnitudes
// along the gradient instead of jumping at four direction-bin boundaries.
module canny_direction_nms(
 input wire clk,rst_n,stable_mode,in_valid,input wire [16:0] a,b,c,d,e,f,g,h,i,
 input wire [15:0] x,y,
 output reg valid,output reg keep,output reg [10:0] magnitude,output reg [15:0] out_x,out_y
);
 wire [1:0] direction=e[16:15];wire [3:0] weight=e[14:11];
 reg [10:0] ax0,ax1,diag0,diag1,legacy0,legacy1;
 always @(*)begin
  if(!direction[1])begin
   ax0=d[10:0];ax1=f[10:0];diag0=direction[0] ? g[10:0]:a[10:0];diag1=direction[0] ? c[10:0]:i[10:0];
  end else begin
   ax0=b[10:0];ax1=h[10:0];diag0=direction[0] ? c[10:0]:a[10:0];diag1=direction[0] ? g[10:0]:i[10:0];
  end
  case(direction)
   0:begin legacy0=d[10:0];legacy1=f[10:0];end
   1:begin legacy0=a[10:0];legacy1=i[10:0];end
   2:begin legacy0=b[10:0];legacy1=h[10:0];end
   default:begin legacy0=c[10:0];legacy1=g[10:0];end
  endcase
 end
 reg [14:0] reference0,reference1,center1;
 reg v1,legacy_keep,stable1;reg [10:0] mag1;reg [15:0] x1,y1;
 always @(posedge clk)begin
  reference0<=(4'd8-weight)*{4'd0,ax0}+weight*{4'd0,diag0};
  reference1<=(4'd8-weight)*{4'd0,ax1}+weight*{4'd0,diag1};
  center1<={1'b0,e[10:0],3'b0};mag1<=e[10:0];x1<=x;y1<=y;
  legacy_keep<=e[10:0]>legacy0 && e[10:0]>=legacy1;stable1<=stable_mode;
  keep<=stable1 ? center1>reference0 && center1>=reference1:legacy_keep;
  magnitude<=mag1;out_x<=x1;out_y<=y1;
 end
 always @(posedge clk or negedge rst_n)if(!rst_n)begin v1<=0;valid<=0;end else begin v1<=in_valid;valid<=v1;end
endmodule
`endif
