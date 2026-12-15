`ifndef SHAPE_FOREGROUND_PIPELINE_V
`define SHAPE_FOREGROUND_PIPELINE_V
// Grayscale black hat with a separable 25x3 rectangle:
// horizontal max, vertical max, vertical min, horizontal min, minus aligned gray.
// Two rows of each of horizontal max, vertical max and gray share the existing
// 64-bit per-column store. Effective output guard is 24 pixels by two rows.
module shape_foreground_pipeline #(parameter WIDTH=1920,HEIGHT=1080,EXTERNAL_HISTORY=0,EXTERNAL_FILTER=0)(
 input wire clk,rst_n,in_valid,input wire [7:0] gray_in,background_level,
 input wire bright_lines,soft_ink,input wire [10:0] high_thresh,input wire [15:0] x_in,y_in,
 output wire edge_out,edge_valid,output wire [15:0] x_out,y_out,
 output wire hist_re,hist_we,output wire [15:0] hist_ra,hist_wa,
 output wire [63:0] hist_wdata,input wire [63:0] hist_rdata,
 output wire class_valid,output wire [1:0] candidate_class,output wire [15:0] class_x,class_y,
 output reg local_ink_bit);
 localparam XB=$clog2(WIDTH);
 function [7:0] max2(input [7:0] a,b);begin max2=a>b ? a:b;end endfunction
 function [7:0] min2(input [7:0] a,b);begin min2=a<b ? a:b;end endfunction

 reg [7:0] gray_taps[0:11],close_taps[0:3],aligned_taps[0:11],bright_taps[0:11];
 reg [7:0] max_group[0:19],min_group[0:19];
 reg [7:0] max_pair0,max_pair1,max_tail,min_pair0,min_pair1,min_tail;
 reg [7:0] max_first,max4,max_last,min_first,min4,min_last;
 reg [7:0] max_second,min_second,max_result,min_result;
 reg [1:0] max_samples,min_samples;
 reg [4:0] max_valid,min_valid;
 reg [7:0] max_gray[0:4],min_gray[0:4],min_bright[0:4];
 reg [15:0] max_x[0:4],max_y[0:4],min_x[0:4],min_y[0:4];
 reg column_valid,vertical_valid;
 reg [15:0] column_x,column_y,vertical_x,vertical_y;
 reg [7:0] column_max,column_gray,vertical_close,vertical_gray,vertical_bright;
 wire [63:0] rows_q;
 wire [7:0] v_max=max2(max2(column_max,rows_q[7:0]),rows_q[15:8]);
 wire [7:0] v_min=min2(min2(v_max,rows_q[23:16]),rows_q[31:24]);

 // Reuse the rolling extrema of spans of five at offsets 0,5,10,15,20.
 // These disjoint spans cover exactly the 25 samples of the full window.
 generate
  if(EXTERNAL_HISTORY)begin: shared_rows
   assign rows_q=hist_rdata;
  end else begin: local_rows
   reg [63:0] rows[0:WIDTH-1];reg [63:0] q;
   always @(posedge clk)begin
    if(hist_re)q<=rows[hist_ra[XB-1:0]];
    if(hist_we)rows[hist_wa[XB-1:0]]<=hist_wdata;
   end
   assign rows_q=q;
  end
 endgenerate

 assign hist_re=max_valid[4];assign hist_ra=max_x[4];
 assign hist_we=column_valid;assign hist_wa=column_x;
 assign hist_wdata={16'd0,rows_q[39:32],column_gray,rows_q[23:16],v_max,rows_q[7:0],column_max};
 integer k;
 always @(posedge clk)begin
  max_pair0<=max2(gray_in,gray_taps[0]);max_pair1<=max2(gray_taps[1],gray_taps[2]);max_tail<=gray_taps[3];
  min_pair0<=min2(vertical_close,close_taps[0]);min_pair1<=min2(close_taps[1],close_taps[2]);min_tail<=close_taps[3];
  max_first<=max2(max2(max_pair0,max_pair1),max_tail);
  min_first<=min2(min2(min_pair0,min_pair1),min_tail);
  if(max_samples[1])begin
   max_group[0]<=max_first;
   for(k=1;k<20;k=k+1)max_group[k]<=max_group[k-1];
  end
  if(min_samples[1])begin
   min_group[0]<=min_first;
   for(k=1;k<20;k=k+1)min_group[k]<=min_group[k-1];
  end
  max4<=max2(max2(max_first,max_group[4]),max2(max_group[9],max_group[14]));max_last<=max_group[19];
  min4<=min2(min2(min_first,min_group[4]),min2(min_group[9],min_group[14]));min_last<=min_group[19];
  max_second<=max2(max4,max_last);min_second<=min2(min4,min_last);
  max_result<=max_second;min_result<=min_second;
  if(in_valid)begin
   gray_taps[0]<=gray_in;
   for(k=1;k<12;k=k+1)gray_taps[k]<=gray_taps[k-1];
  end
  max_gray[0]<=gray_taps[11];max_x[0]<=x_in-12;max_y[0]<=y_in;
  column_max<=max_result;column_gray<=max_gray[4];
  column_x<=max_x[4];column_y<=max_y[4];
  vertical_close<=v_min;vertical_gray<=rows_q[47:40];vertical_bright<=rows_q[23:16];
  vertical_x<=column_x;vertical_y<=column_y-2;
  if(vertical_valid)begin
   close_taps[0]<=vertical_close;aligned_taps[0]<=vertical_gray;bright_taps[0]<=vertical_bright;
   for(k=1;k<4;k=k+1)close_taps[k]<=close_taps[k-1];
   for(k=1;k<12;k=k+1)begin
    aligned_taps[k]<=aligned_taps[k-1];bright_taps[k]<=bright_taps[k-1];
   end
  end
  min_gray[0]<=aligned_taps[11];min_bright[0]<=bright_taps[11];min_x[0]<=vertical_x-12;min_y[0]<=vertical_y;
  for(k=1;k<5;k=k+1)begin
   max_gray[k]<=max_gray[k-1];max_x[k]<=max_x[k-1];max_y[k]<=max_y[k-1];
   min_gray[k]<=min_gray[k-1];min_bright[k]<=min_bright[k-1];min_x[k]<=min_x[k-1];min_y[k]<=min_y[k-1];
  end
 end
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin max_valid<=0;column_valid<=0;vertical_valid<=0;min_valid<=0;max_samples<=0;min_samples<=0;end
  else begin
   max_samples<={max_samples[0],in_valid};min_samples<={min_samples[0],vertical_valid};
   max_valid<={max_valid[3:0],in_valid && x_in>=24 && x_in<WIDTH};
   column_valid<=max_valid[4];vertical_valid<=column_valid && column_y>=4 && column_y<HEIGHT;
   min_valid<={min_valid[3:0],vertical_valid && vertical_x>=36};
  end
 end

 reg residual_valid;
 reg [7:0] residual,background,foreground,paper;
 reg local_dark;
 reg [15:0] rx,ry;
 wire [7:0] close_gray=min_result;
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin residual_valid<=0;residual<=0;background<=0;foreground<=0;paper<=0;local_dark<=0;rx<=0;ry<=0;end
  else begin
   residual_valid<=min_valid[4] && min_y[4]>=24 && min_y[4]<HEIGHT-24;
   residual<=close_gray>=min_gray[4] ? close_gray-min_gray[4]:8'd0;
   local_dark<={1'b0,min_bright[4]}>={1'b0,min_gray[4]}+9'd56;
   background<=close_gray;foreground<=min_gray[4];paper<=background_level;
   rx<=min_x[4];ry<=min_y[4];
  end
 end
 wire [7:0] threshold=high_thresh<16 ? 8'd16:high_thresh>64 ? 8'd64:high_thresh[7:0];
 wire [7:0] ink_threshold=soft_ink ? (threshold>>1):threshold-(threshold>>2);
 // Relative contrast limits sensitivity to multiplicative changes in lighting.
 wire blackhat_ink=residual>=ink_threshold &&
    ({residual,2'b00}+{2'd0,residual})>={2'd0,background};
 // Keep solid interiors wider than the closing window for shape measurements.
 // The darker cutoff limits spill into medium gray shadows.
 wire solid_ink=({2'd0,foreground}<<1)+{2'd0,threshold[7:2]}<{2'd0,paper};
 // A thick dark stroke can fill the closing window. Restore its core
 // only where the nearby dilation still finds a much brighter pixel.
 wire digit_ink=blackhat_ink || (solid_ink && local_dark);
 wire shape_ink=residual>=threshold && {residual,2'b00}>={2'd0,background}
    && {2'd0,foreground,1'b0}<{3'd0,paper}+{3'd0,paper[7:1]};
 reg cv;reg [1:0] cls;reg [15:0] cx,cy;
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin cv<=0;cls<=0;cx<=0;cy<=0;local_ink_bit<=0;end
  else begin
   cv<=residual_valid;cls<=solid_ink || shape_ink ? 2'd2:2'd0;
   cx<=rx;cy<=ry;local_ink_bit<=digit_ink;
  end
 end
 assign class_valid=cv;assign candidate_class=cls;assign class_x=cx;assign class_y=cy;
 generate if(!EXTERNAL_FILTER)begin: area
  component8_filter #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.INPUT_BORDER(24),.MIN_COMPONENT_PIXELS(8)) u_area(
   .clk(clk),.rst_n(rst_n),.in_valid(cv),.edge_class(cls),.x_in(cx),.y_in(cy),
   .edge_out(edge_out),.edge_valid(edge_valid),.x_out(x_out),.y_out(y_out));
 end else begin assign edge_out=0;assign edge_valid=0;assign x_out=0;assign y_out=0;end endgenerate
endmodule
`endif
