`ifndef COMPONENT8_FILTER_V
`define COMPONENT8_FILTER_V
`include "canny_thin_window.v"
// Exact rejection of candidate 8-connected components smaller than eight pixels.
// Proof: if a component has >=8 vertices, BFS from ANY vertex reaches >=8
// vertices in at most 7 steps. All such paths fit a centered 15x15 window.
// Hysteresis is deliberately BOUNDED: a weak vertex needs a strong candidate
// reachable within seven 8-neighbour steps. This is not global recursive Canny.
module component8_filter #(parameter WIDTH=1920,HEIGHT=1080,INPUT_BORDER=4,
 parameter MIN_COMPONENT_PIXELS=8, DYNAMIC_BORDER=0, ALT_INPUT_BORDER=24, REFINE_CANNY=0,EXTERNAL_HISTORY=0,EXTRA_GUARD=0,THIN_CANNY=1,DYNAMIC_THIN_BYPASS=0)(
 input wire clk,rst_n,in_valid,
 input wire [1:0] edge_class,
 input wire [15:0] x_in,y_in,input wire select_alt_border,extra_guard,bypass_thinning,
 output reg edge_out,edge_valid,
 output reg [15:0] x_out,y_out,
 output wire hist_re,hist_we,output wire [15:0] hist_ra,hist_wa,
 output wire [27:0] hist_wdata,input wire [27:0] hist_rdata
);
 localparam SIDE=15,N=225,RADIUS=7,BORDER=INPUT_BORDER+RADIUS;
 wire [15:0] input_border=DYNAMIC_BORDER && select_alt_border ? ALT_INPUT_BORDER:INPUT_BORDER+(EXTRA_GUARD && extra_guard ? 1:0);
 wire [15:0] border=input_border+RADIUS;
 localparam XB=$clog2(WIDTH);
 // Pack all 14 row histories in one RAM word to avoid small-memory wastage.
 wire [27:0] previous_rows;
 reg [1:0] class_d;
 reg [15:0] xd,yd;
 reg de_d;
 wire [1:0] clean_class=(x_in>=border && x_in<WIDTH-border &&
                              y_in>=border && y_in<HEIGHT-border) ? edge_class:2'd0;
 assign hist_re=in_valid;assign hist_we=de_d;assign hist_ra=x_in;assign hist_wa=xd;
 assign hist_wdata={previous_rows[25:0],class_d};
 generate if(EXTERNAL_HISTORY)begin: external_rows
  assign previous_rows=hist_rdata;
 end else begin: internal_rows
  reg [27:0] rows[0:WIDTH-1];reg [27:0] q;
  always @(posedge clk)begin
   if(in_valid)q<=rows[x_in[XB-1:0]];
   if(de_d)rows[xd[XB-1:0]]<=hist_wdata;
  end
  assign previous_rows=q;
 end endgenerate
 always @(posedge clk) begin
   if(in_valid) begin
     class_d<=clean_class;xd<=x_in;yd<=y_in;
   end
 end
 reg [1:0] columns[0:14][0:13];
 reg [224:0] window_candidates,window_strong;
 reg window_valid;
 reg [15:0] window_x,window_y;
 integer rr,cc;
 reg [1:0] right_value;
 always @(posedge clk or negedge rst_n) begin
   if(!rst_n) begin
     de_d<=0;window_valid<=0;window_candidates<=0;window_strong<=0;window_x<=0;window_y<=0;
     for(rr=0;rr<15;rr=rr+1) for(cc=0;cc<14;cc=cc+1) columns[rr][cc]<=0;
   end else begin
     de_d<=in_valid;window_valid<=0;
     if(de_d) begin
       for(rr=0;rr<15;rr=rr+1) begin
         // rr=0 is y-14, rr=14 is the newest row.
         right_value=rr==14 ? class_d : ((previous_rows >> ((13-rr)*2)) & 2'b11);
         columns[rr][0]<=right_value;
         for(cc=1;cc<14;cc=cc+1) columns[rr][cc]<=columns[rr][cc-1];
         for(cc=0;cc<15;cc=cc+1) begin
           if(cc==14) begin
             window_candidates[rr*15+cc]<=right_value!=0;
             window_strong[rr*15+cc]<=right_value==2;
           end else begin
             window_candidates[rr*15+cc]<=columns[rr][13-cc]!=0;
             window_strong[rr*15+cc]<=columns[rr][13-cc]==2;
           end
         end
       end
       if(xd>=input_border+14 && yd>=input_border+14 && xd<WIDTH-input_border) begin
         window_valid<=1;window_x<=xd-7;window_y<=yd-7;
       end
     end
   end
 end
 wire [224:0] reach[0:7];
 // Canny-only refinement shares the existing class window; PCB stays exact.
 wire refine=REFINE_CANNY && !(DYNAMIC_BORDER && select_alt_border);
 wire thin_center;
 generate if(REFINE_CANNY && THIN_CANNY)begin: refine_window
   canny_thin_window u_thin(.clk(clk),.window_bits(window_candidates),.center(thin_center));
 end else begin assign thin_center=1'b1;end endgenerate
 // Keep span/area/hysteresis independent of this diagnostic thinning switch.
 wire use_thinning=THIN_CANNY && !(DYNAMIC_THIN_BYPASS && bypass_thinning);
 reg [7:0] refine_pipe,use_thin_pipe;
 reg [7:4] thin_delay;
 always @(posedge clk)begin
   refine_pipe<={refine_pipe[6:0],refine};
   use_thin_pipe<={use_thin_pipe[6:0],use_thinning};
   thin_delay<={thin_delay[6:4],thin_center};
 end
 // A compact 3x3 / 4x4 component can pass area>=8 yet still be a speckle.
 // Require a span of at least five pixels on either axis, measured only on
 // the center-reachable graph. Long one-pixel lines and endpoints survive.
 function span5(input [14:0] occupancy);
 integer j;begin span5=0;
   for(j=0;j<11;j=j+1)span5=span5 || (occupancy[j] && |(occupancy >> (j+4)));
 end endfunction
 reg [14:0] occupied_rows,occupied_cols;
 wire [14:0] current_cols;
 genvar column;
 generate for(column=0;column<15;column=column+1)begin: occupancy
   wire [14:0] bits;
   for(genvar row=0;row<15;row=row+1)begin: rows
     assign bits[row]=reach[7][row*15+column];
   end
   assign current_cols[column]=|bits;
 end endgenerate
 reg span_ok,thin1,thin2,refine1,refine2,use_thin1,use_thin2;

 reg [224:0] mask_pipe[0:7],strong_pipe[0:7];
 reg [15:0] px[0:7],py[0:7];
 reg [7:0] valid_pipe;
 reg [224:0] seed;
 assign reach[0]=seed;
 always @(posedge clk) begin
   mask_pipe[0]<=window_candidates;strong_pipe[0]<=window_strong;
   px[0]<=window_x;py[0]<=window_y;
   seed<=window_candidates[112] ? (225'b1<<112):225'b0;
 end
 always @(posedge clk or negedge rst_n)
   if(!rst_n) valid_pipe<=0;else valid_pipe<={valid_pipe[6:0],window_valid};
 genvar stage,yy,xx;
 generate for(stage=1;stage<=7;stage=stage+1) begin: grow
   always @(posedge clk) begin
     mask_pipe[stage]<=mask_pipe[stage-1];strong_pipe[stage]<=strong_pipe[stage-1];
     px[stage]<=px[stage-1];py[stage]<=py[stage-1];
   end
   for(yy=0;yy<15;yy=yy+1) begin: row
     for(xx=0;xx<15;xx=xx+1) begin: col
       localparam P=yy*15+xx;
       wire left=(xx>0) ? reach[stage-1][P-(xx>0 ? 1:0)]:1'b0;
       wire right=(xx<14) ? reach[stage-1][P+(xx<14 ? 1:0)]:1'b0;
       wire up=(yy>0) ? reach[stage-1][P-(yy>0 ? 15:0)]:1'b0;
       wire down=(yy<14) ? reach[stage-1][P+(yy<14 ? 15:0)]:1'b0;
       wire ul=(yy>0 && xx>0) ? reach[stage-1][P-(yy>0 && xx>0 ? 16:0)]:1'b0;
       wire ur=(yy>0 && xx<14) ? reach[stage-1][P-(yy>0 && xx<14 ? 14:0)]:1'b0;
       wire dl=(yy<14 && xx>0) ? reach[stage-1][P+(yy<14 && xx>0 ? 14:0)]:1'b0;
       wire dr=(yy<14 && xx<14) ? reach[stage-1][P+(yy<14 && xx<14 ? 16:0)]:1'b0;
       reg q;
       always @(posedge clk) q<=mask_pipe[stage-1][P] &&
                    (reach[stage-1][P] || left || right || up || down || ul || ur || dl || dr);
       assign reach[stage][P]=q;
     end
   end
 end endgenerate
 function [2:0] pop5(input [4:0] bits);
 begin pop5=({2'b0,bits[0]}+{2'b0,bits[1]})+({2'b0,bits[2]}+{2'b0,bits[3]})+{2'b0,bits[4]};end
 endfunction
 reg [4:0] row_counts[0:14];reg [14:0] row_hits;
 reg [6:0] group_counts[0:4];reg [4:0] group_hits;
 reg v1,v2;reg [15:0] x1,y1,x2,y2;
 wire [8:0] total=({2'b0,group_counts[0]}+{2'b0,group_counts[1]})+
                   ({2'b0,group_counts[2]}+{2'b0,group_counts[3]})+{2'b0,group_counts[4]};
 integer k;
 always @(posedge clk) begin
   occupied_cols<=current_cols;
   for(k=0;k<15;k=k+1) begin
     occupied_rows[k]<=|reach[7][k*15+:15];
     row_counts[k]<={2'b0,pop5(reach[7][k*15+:5])}+{2'b0,pop5(reach[7][k*15+5+:5])}+{2'b0,pop5(reach[7][k*15+10+:5])};
     row_hits[k]<=|(reach[7][k*15+:15] & strong_pipe[7][k*15+:15]);
   end
   for(k=0;k<5;k=k+1) begin
     group_counts[k]<={2'b0,row_counts[k*3]}+{2'b0,row_counts[k*3+1]}+{2'b0,row_counts[k*3+2]};
     group_hits[k]<=|row_hits[k*3+:3];
   end
   span_ok<=span5(occupied_rows) || span5(occupied_cols);
   thin1<=thin_delay[7];thin2<=thin1;
   refine1<=refine_pipe[7];refine2<=refine1;
   use_thin1<=use_thin_pipe[7];use_thin2<=use_thin1;
   x1<=px[7];y1<=py[7];x2<=x1;y2<=y1;
 end
 always @(posedge clk or negedge rst_n) begin
   if(!rst_n) begin v1<=0;v2<=0;edge_valid<=0;edge_out<=0;x_out<=0;y_out<=0;end
   else begin
     v1<=valid_pipe[7];v2<=v1;edge_valid<=v2;x_out<=x2;y_out<=y2;
     edge_out<=total>=MIN_COMPONENT_PIXELS && |group_hits &&
               (!refine2 || (span_ok && (!use_thin2 || thin2)));
   end
 end
endmodule
`endif

