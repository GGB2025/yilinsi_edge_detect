`ifndef SHAPE_BACKGROUND_LEVEL_V
`define SHAPE_BACKGROUND_LEVEL_V
// Bright-paper estimate: peak of three consecutive ROI pixels rejects isolated
// bright impulses. Previous completed-frame level; held/smoothed per frame.
module shape_background_level #(parameter WIDTH=1920,HEIGHT=1080)(
 input wire clk,rst_n,frame_start,in_valid,input wire [7:0] gray,
 input wire [15:0] x,y,output reg [7:0] level,output reg ready);
 reg [7:0] p1,p2,peak;reg [1:0] run;reg sampled;
 wire take=in_valid && x>=WIDTH/8 && x<WIDTH-WIDTH/8 && y>=HEIGHT/8 && y<HEIGHT-HEIGHT/8;
 wire [7:0] m=gray<p1 ? gray:p1;
 wire [7:0] stable_bright=m<p2 ? m:p2;
 wire [9:0] smooth={2'b0,level}+({2'b0,level}<<1)+{2'b0,peak}+10'd2;
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin level<=220;ready<=0;p1<=0;p2<=0;peak<=0;run<=0;sampled<=0;end
  else if(frame_start)begin
   if(sampled)begin level<=ready ? smooth[9:2]:peak;ready<=1;end
   peak<=0;run<=0;sampled<=0;
  end else if(take)begin
   p2<=p1;p1<=gray;if(run!=2)run<=run+1'b1;
   if(run==2)begin sampled<=1;if(stable_bright>peak)peak<=stable_bright;end
  end else run<=0;
 end
endmodule
`endif
