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

 reg [7:0] gray_taps[0:23],close_taps[0:23],aligned_taps[0:11];
 wire [7:0] max_leaf[0:31],min_leaf[0:31];
 reg [4:0] max_valid,min_valid;
 reg [7:0] max_gray[0:4],min_gray[0:4];
 reg [15:0] max_x[0:4],max_y[0:4],min_x[0:4],min_y[0:4];
 reg column_valid,vertical_valid;
 reg [15:0] column_x,column_y,vertical_x,vertical_y;
 reg [7:0] column_max,column_gray,vertical_close,vertical_gray;
 wire [63:0] rows_q;
 wire [7:0] v_max=max2(max2(column_max,rows_q[7:0]),rows_q[15:8]);
 wire [7:0] v_min=min2(min2(v_max,rows_q[23:16]),rows_q[31:24]);

 genvar i,s;
 generate
  for(i=0;i<32;i=i+1)begin: taps
   if(i<24)begin assign max_leaf[i]=gray_taps[i];assign min_leaf[i]=close_taps[i];end
   else if(i==24)begin assign max_leaf[i]=gray_in;assign min_leaf[i]=vertical_close;end
   else begin assign max_leaf[i]=0;assign min_leaf[i]=255;end
  end
  for(s=0;s<5;s=s+1)begin: reduce
   localparam N=16>>s;
   reg [7:0] max_q[0:N-1],min_q[0:N-1];
   for(i=0;i<N;i=i+1)begin: pair_
    wire [7:0] a,b,c,d;
    if(s==0)begin
     assign a=max_leaf[2*i];assign b=max_leaf[2*i+1];
     assign c=min_leaf[2*i];assign d=min_leaf[2*i+1];
    end else begin
     assign a=reduce[s-1].max_q[2*i];assign b=reduce[s-1].max_q[2*i+1];
     assign c=reduce[s-1].min_q[2*i];assign d=reduce[s-1].min_q[2*i+1];
    end
    always @(posedge clk)begin max_q[i]<=max2(a,b);min_q[i]<=min2(c,d);end
   end
  end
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
  if(in_valid)begin
   gray_taps[0]<=gray_in;
   for(k=1;k<24;k=k+1)gray_taps[k]<=gray_taps[k-1];
  end
  max_gray[0]<=gray_taps[11];max_x[0]<=x_in-12;max_y[0]<=y_in;
  column_max<=reduce[4].max_q[0];column_gray<=max_gray[4];
  column_x<=max_x[4];column_y<=max_y[4];
  vertical_close<=v_min;vertical_gray<=rows_q[47:40];
  vertical_x<=column_x;vertical_y<=column_y-2;
  if(vertical_valid)begin
   close_taps[0]<=vertical_close;aligned_taps[0]<=vertical_gray;
   for(k=1;k<24;k=k+1)close_taps[k]<=close_taps[k-1];
   for(k=1;k<12;k=k+1)aligned_taps[k]<=aligned_taps[k-1];
  end
  min_gray[0]<=aligned_taps[11];min_x[0]<=vertical_x-12;min_y[0]<=vertical_y;
  for(k=1;k<5;k=k+1)begin
   max_gray[k]<=max_gray[k-1];max_x[k]<=max_x[k-1];max_y[k]<=max_y[k-1];
   min_gray[k]<=min_gray[k-1];min_x[k]<=min_x[k-1];min_y[k]<=min_y[k-1];
  end
 end
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin max_valid<=0;column_valid<=0;vertical_valid<=0;min_valid<=0;end
  else begin
   max_valid<={max_valid[3:0],in_valid && x_in>=24 && x_in<WIDTH};
   column_valid<=max_valid[4];vertical_valid<=column_valid && column_y>=4 && column_y<HEIGHT;
   min_valid<={min_valid[3:0],vertical_valid && vertical_x>=36};
  end
 end

 reg residual_valid;
 reg [7:0] residual,background,foreground,paper;
 reg [15:0] rx,ry;
 wire [7:0] close_gray=reduce[4].min_q[0];
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin residual_valid<=0;residual<=0;background<=0;foreground<=0;paper<=0;rx<=0;ry<=0;end
  else begin
   residual_valid<=min_valid[4] && min_y[4]>=24 && min_y[4]<HEIGHT-24;
   residual<=close_gray>=min_gray[4] ? close_gray-min_gray[4]:8'd0;
   background<=close_gray;foreground<=min_gray[4];paper<=background_level;
   rx<=min_x[4];ry<=min_y[4];
  end
 end
 wire [7:0] threshold=high_thresh<16 ? 8'd16:high_thresh>64 ? 8'd64:high_thresh[7:0];
 wire [7:0] ink_threshold=soft_ink ? (threshold>>1):threshold;
 // Relative contrast limits sensitivity to multiplicative changes in lighting.
 wire blackhat_ink=residual>=ink_threshold && {residual,3'b000}>={3'd0,background};
 // Keep solid interiors wider than the closing window for shape measurements.
 // The darker cutoff limits spill into medium gray shadows.
 wire solid_ink=({2'd0,foreground}<<1)+{2'd0,threshold[7:2]}<{2'd0,paper};
 wire digit_ink=blackhat_ink || solid_ink;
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
