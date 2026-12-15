`ifndef DIGIT_FRAME_QUALITY_V
`define DIGIT_FRAME_QUALITY_V
// Spatial luma energy of the actual 960x540 stored-image canvas. Only a
// tiebreaker after recognition confidence; no score can authorize a digit.
module digit_frame_quality #(parameter WIDTH=1920,HEIGHT=1080)(
 input wire clk,rst_n,vs,de,input wire [7:0] r,g,b,
 output reg [23:0] quality);
 reg [10:0] x,y;reg de_d,vs_d;reg [7:0] previous;
 reg [23:0] energy;reg [7:0] gray;reg useful;
 wire [15:0] luma=r*16'd77+g*16'd150+b*16'd29;
 wire [7:0] delta=gray>previous ? gray-previous:previous-gray;
 wire [24:0] addition={1'b0,energy}+(delta>8 ? {17'd0,delta}:25'd0);
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin x<=0;y<=0;de_d<=0;vs_d<=0;previous<=0;energy<=0;quality<=0;gray<=0;useful<=0;end
  else begin
   de_d<=de;vs_d<=vs;gray<=luma[15:8];
   useful<=de && x>WIDTH/4 && x<3*WIDTH/4 && y>=HEIGHT/4 && y<3*HEIGHT/4;
   previous<=gray;
   if(useful)energy<=addition[24] ? 24'hffffff:addition[23:0];
   if(vs && !vs_d)begin quality<=energy;energy<=0;end
   if(vs)begin x<=0;y<=0;end
   else begin if(de)x<=x+1'b1;else x<=0;if(de_d && !de)y<=y+1'b1;end
  end
 end
endmodule
`endif
