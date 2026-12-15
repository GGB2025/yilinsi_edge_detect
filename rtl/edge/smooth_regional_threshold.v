`ifndef SMOOTH_REGIONAL_THRESHOLD_V
`define SMOOTH_REGIONAL_THRESHOLD_V
// Fetch two rows of the current frame's score grid during line blank.
// Bilinear interpolation avoids hard region seams. H never falls below T.
module smooth_regional_threshold #(parameter WIDTH=1920,HEIGHT=1080,TW=80,TH=45)(
 input wire clk,rst_n,enable,split_layout,in_valid,keep,
 input wire [10:0] magnitude,base_threshold,input wire [15:0] x,y,
 input wire [3:0] tile_score,output wire [9:0] tile_index,
 output reg valid,output reg [1:0] edge_class,output reg [15:0] out_x,out_y
);
 localparam COLS=WIDTH/TW,ROWS=HEIGHT/TH;
 function [15:0] source_y_at;
  input [15:0] yy;input split_;reg [16:0] z;
  begin z=yy;if(split_)z=yy<HEIGHT/4 ? 0:2*(yy-HEIGHT/4)-(yy-HEIGHT/4)%2;source_y_at=z>=HEIGHT ? HEIGHT-1:z;end
 endfunction
 function [4:0] region_row;
  input [15:0] yy;integer j;
  begin region_row=0;for(j=1;j<ROWS;j=j+1)if(yy>=j*TH)region_row=j;end
 endfunction
 wire [15:0] sx=split_layout ? (x<WIDTH/2 ? x:x-WIDTH/2)*2-x[0]:x;
 wire [15:0] sy=source_y_at(y,split_layout);
 reg [4:0] col;integer i;
 always @(*)begin col=0;for(i=1;i<COLS;i=i+1)if(sx>=i*TW)col=i;end
 wire [4:0] row=region_row(sy);
 reg prior_valid,started,fetch_active,fetch_valid,cache_ready;
 reg [15:0] last_y;reg [4:0] cached_row;reg [5:0] request_slot,return_slot;
 reg [COLS*4-1:0] top_scores,bottom_scores;
 wire [4:0] next_row=region_row(source_y_at(last_y+1'b1,split_layout));
 wire [4:0] fetch_row=request_slot<COLS ? cached_row:cached_row==ROWS-1 ? cached_row:cached_row+1'b1;
 assign tile_index=fetch_active ? fetch_row*COLS+(request_slot<COLS ? request_slot:request_slot-COLS):0;
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
   prior_valid<=0;started<=0;fetch_active<=0;fetch_valid<=0;cache_ready<=0;last_y<=0;cached_row<=0;
   request_slot<=0;return_slot<=0;top_scores<=0;bottom_scores<=0;
  end else begin
   prior_valid<=in_valid;if(in_valid)last_y<=y;
   fetch_valid<=fetch_active;return_slot<=request_slot;
   if(fetch_active)begin if(request_slot==2*COLS-1)fetch_active<=0;else request_slot<=request_slot+1'b1;end
   if(fetch_valid)begin
    if(return_slot<COLS)top_scores[return_slot*4+:4]<=tile_score;
    else bottom_scores[(return_slot-COLS)*4+:4]<=tile_score;
    if(return_slot==2*COLS-1)cache_ready<=1;
   end
   if(enable && ((!started && in_valid) || (started && prior_valid && !in_valid && next_row!=cached_row)))begin
    started<=1;fetch_active<=1;fetch_valid<=0;cache_ready<=0;request_slot<=0;cached_row<=!started ? row:next_row;
   end
  end
 end
 reg [4:0] col0,row0;reg [6:0] tx0,tx1;reg [5:0] ty0,ty1,ty2;
 reg [3:0] q00,q01,q10,q11;reg [10:0] top2,bottom2;reg [15:0] weighted3,numerator4;
 reg [25:0] reciprocal4;reg [15:0] remainder5;reg [5:0] quotient5;
 reg [6:0] v,k,a,cold;reg [10:0] mag[0:6],base[0:6];reg [15:0] px[0:6],py[0:6];
 wire [4:0] right_col=col0==COLS-1 ? col0:col0+1'b1;
 wire [6:0] wx0=TW-tx1;wire [5:0] wy0=TH-ty2;
 wire [15:0] rounded_weighted=weighted3+16'd900;
 wire [5:0] noise_add=quotient5+(remainder5>=1800);
 wire [11:0] raw_high={1'b0,base[5]}+noise_add;
 reg [10:0] high;wire [10:0] low=high-(high>>2);integer j;
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
   col0<=0;row0<=0;tx0<=0;tx1<=0;ty0<=0;ty1<=0;ty2<=0;
   q00<=0;q01<=0;q10<=0;q11<=0;top2<=0;bottom2<=0;weighted3<=0;numerator4<=0;reciprocal4<=0;remainder5<=0;quotient5<=0;
   v<=0;k<=0;a<=0;cold<=0;high<=8;valid<=0;edge_class<=0;out_x<=0;out_y<=0;
   for(j=0;j<7;j=j+1)begin mag[j]<=0;base[j]<=0;px[j]<=0;py[j]<=0;end
  end else begin
   col0<=col;row0<=row;tx0<=sx-col*TW;ty0<=sy-row*TH;
   q00<=top_scores[col0*4+:4];q01<=top_scores[right_col*4+:4];q10<=bottom_scores[col0*4+:4];q11<=bottom_scores[right_col*4+:4];tx1<=tx0;ty1<=ty0;
   top2<=q00*wx0+q01*tx1;bottom2<=q10*wx0+q11*tx1;ty2<=ty1;
   weighted3<=top2*wy0+bottom2*ty2;
   // Exact floor(N/1800) via a reciprocal and one correction, N<=54900.
   reciprocal4<=rounded_weighted*16'd582;numerator4<=rounded_weighted;
   quotient5<=reciprocal4[25:20];remainder5<=numerator4-reciprocal4[25:20]*16'd1800;
   high<=!a[5] ? base[5]:raw_high<8 ? 11'd8:raw_high>({1'b0,base[5]}<<1) ? base[5]<<1:raw_high[10:0];
   v<={v[5:0],in_valid};k<={k[5:0],keep};a<={a[5:0],enable};cold[0]<=0;cold[1]<=a[0] && !(cache_ready && row0==cached_row);
   for(j=2;j<7;j=j+1)cold[j]<=cold[j-1];
   mag[0]<=magnitude;base[0]<=base_threshold;px[0]<=x;py[0]<=y;
   for(j=1;j<7;j=j+1)begin mag[j]<=mag[j-1];base[j]<=base[j-1];px[j]<=px[j-1];py[j]<=py[j-1];end
   valid<=v[6];out_x<=px[6];out_y<=py[6];edge_class<=!k[6] || cold[6] ? 0:mag[6]>=high ? 2:mag[6]>=low ? 1:0;
  end
 end
endmodule
`endif
