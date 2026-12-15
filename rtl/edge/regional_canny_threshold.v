`ifndef REGIONAL_CANNY_THRESHOLD_V
`define REGIONAL_CANNY_THRESHOLD_V
// Retain NMS ridges; adapt only the Canny high/low gradient thresholds.
// Coordinates are global, so no filter is reset at an 80x45 boundary.
module regional_canny_threshold #(parameter WIDTH=1920,HEIGHT=1080,TW=80,TH=45)(
 input wire clk,rst_n,enable,split_layout,in_valid,keep,
 input wire [10:0] magnitude,base_threshold,input wire [15:0] x,y,
 input wire [3:0] tile_score,output reg [9:0] tile_index,
 output reg valid,output reg [1:0] edge_class,output reg [15:0] out_x,out_y
);
 localparam COLS=WIDTH/TW,ROWS=HEIGHT/TH;
 reg [15:0] source_x,source_y;
 reg [4:0] col,row;integer i;
 always @(*)begin
  source_x=x;source_y=y;
  if(split_layout)begin
   source_x=(x<WIDTH/2 ? x:x-WIDTH/2)*2-x[0];
   source_y=y>=HEIGHT/4 ? (y-HEIGHT/4)*2-((y-HEIGHT/4)%2):0;
  end
  col=0;row=0;
  for(i=1;i<COLS;i=i+1)if(source_x>=i*TW)col=i;
  for(i=1;i<ROWS;i=i+1)if(source_y>=i*TH)row=i;
 end
 reg [4:0] row0,col0;
 reg [3:0] v,k,a;reg [10:0] mag[0:3],base[0:3];reg [15:0] px[0:3],py[0:3];
 wire [10:0] adaptive_raw=(base[2]>>1)+{5'd0,tile_score,2'b0};
 wire [10:0] bounded=adaptive_raw<8 ? 11'd8:adaptive_raw>(base[2]<<1) ? (base[2]<<1):adaptive_raw;
 reg [10:0] high;
 wire [10:0] low=high-(high>>2);
 integer j;
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
   row0<=0;col0<=0;tile_index<=0;v<=0;k<=0;a<=0;valid<=0;edge_class<=0;out_x<=0;out_y<=0;high<=8;
   for(j=0;j<4;j=j+1)begin mag[j]<=0;base[j]<=0;px[j]<=0;py[j]<=0;end
  end else begin
   row0<=row;col0<=col;tile_index<=row0*COLS+col0;
   v<={v[2:0],in_valid};k<={k[2:0],keep};a<={a[2:0],enable};
   mag[0]<=magnitude;base[0]<=base_threshold;px[0]<=x;py[0]<=y;
   for(j=1;j<4;j=j+1)begin mag[j]<=mag[j-1];base[j]<=base[j-1];px[j]<=px[j-1];py[j]<=py[j-1];end
   high<=a[2] ? bounded:base[2];
   valid<=v[3];out_x<=px[3];out_y<=py[3];
   edge_class<=!k[3] ? 0:mag[3]>=high ? 2:mag[3]>=low ? 1:0;
  end
 end
endmodule
`endif
