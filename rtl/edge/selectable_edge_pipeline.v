`include "shape_foreground_pipeline.v"
`include "binary_close3.v"
`ifndef SELECTABLE_EDGE_PIPELINE_V
`define SELECTABLE_EDGE_PIPELINE_V
module selectable_edge_pipeline #(parameter WIDTH=1920,HEIGHT=1080,EXTERNAL_STORE=0,REGIONAL=0,ORDINARY_NO_THIN=0,CLOSING=1)(
 input wire clk,rst_n,foreground_mode,in_valid,soft_ink,
 input wire [7:0] gray_in,background_level,input wire [10:0] high_thresh,
 input wire [15:0] x_in,y_in,
 input wire adaptive_enable,split_layout,input wire [31:0] tile_score,input wire tile_ready,output wire [13:0] tile_index,output wire [6:0] tile_row,prefetch_row,
 output wire sobel_valid,sobel_edge,output wire [15:0] sobel_x,sobel_y,
 output wire edge_out,edge_valid,output wire [15:0] x_out,y_out,
 output wire ink_valid,ink_bit,output wire [15:0] ink_x,ink_y,
 output wire [3:0] store_re,store_we,output wire [63:0] store_ra,store_wa,
 output wire [81:0] store_data,input wire [81:0] store_q,
 output wire comp_re,comp_we,output wire [15:0] comp_ra,comp_wa,
 output wire [27:0] comp_data,input wire [27:0] comp_q);
 wire [3:0] cr,cw;wire [63:0] cra,cwa;wire [81:0] cd,cq;
 wire pr,pw;wire [15:0] pra,pwa;wire [63:0] pd,pq;
 wire cv,pv,local_ink;wire [1:0] cc,pc;wire [15:0] cx,cy,px,py;
 canny_pipeline #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.EXTERNAL_HISTORY(1),.EXTERNAL_FILTER(1),.REGIONAL(REGIONAL),.SMALL_TILES(1)) u_canny(
  .sobel_valid(sobel_valid),.sobel_edge(sobel_edge),.sobel_x(sobel_x),.sobel_y(sobel_y),
  .clk(clk),.rst_n(rst_n),.in_valid(in_valid && !foreground_mode),.gray_in(gray_in),.x_in(x_in),.y_in(y_in),.high_thresh(high_thresh),
  .adaptive_enable(adaptive_enable),.split_layout(split_layout),.tile_score(tile_score),.tile_ready(tile_ready),.tile_index(tile_index),.tile_row(tile_row),.prefetch_row(prefetch_row),
  .hist_re(cr),.hist_we(cw),.hist_ra(cra),.hist_wa(cwa),.hist_wdata(cd),.hist_rdata(cq),
  .class_valid(cv),.candidate_class(cc),.class_x(cx),.class_y(cy),.edge_out(),.edge_valid(),.x_out(),.y_out());
 shape_foreground_pipeline #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.EXTERNAL_HISTORY(1),.EXTERNAL_FILTER(1)) u_foreground(
  .clk(clk),.rst_n(rst_n),.in_valid(in_valid && foreground_mode),.gray_in(gray_in),.x_in(x_in),.y_in(y_in),
  .background_level(background_level),.bright_lines(1'b0),.soft_ink(soft_ink),.high_thresh(high_thresh),
  .hist_re(pr),.hist_we(pw),.hist_ra(pra),.hist_wa(pwa),.hist_wdata(pd),.hist_rdata(pq),
  .class_valid(pv),.candidate_class(pc),.class_x(px),.class_y(py),.local_ink_bit(local_ink),.edge_out(),.edge_valid(),.x_out(),.y_out());
 assign ink_valid=pv;assign ink_bit=local_ink;assign ink_x=px;assign ink_y=py;
 genvar k;
 generate for(k=0;k<4;k=k+1)begin: shared_history
  localparam DW=k==3 ? 34:16;
  localparam XB=$clog2(WIDTH);
  wire [DW-1:0] q;
  wire re=rst_n && (foreground_mode ? pr:cr[k]),we=rst_n && (foreground_mode ? pw:cw[k]);
  wire [15:0] ra=foreground_mode ? pra:cra[k*16+:16],wa=foreground_mode ? pwa:cwa[k*16+:16];
  wire [DW-1:0] data=foreground_mode ? {{(DW-16){1'b0}},pd[k*16+:16]}:cd[k*16+:DW];
  assign store_re[k]=re;assign store_we[k]=we;assign store_ra[k*16+:16]=ra;assign store_wa[k*16+:16]=wa;
  assign store_data[k*16+:DW]=data;
  if(EXTERNAL_STORE)begin assign q=store_q[k*16+:DW];end
  else begin: internal_rows
   reg [DW-1:0] rows[0:WIDTH-1];reg [DW-1:0] qr;
   always @(posedge clk)begin if(re)qr<=rows[ra[XB-1:0]];if(we)rows[wa[XB-1:0]]<=data;end
   assign q=qr;
  end
  assign cq[k*16+:DW]=q;assign pq[k*16+:16]=q[15:0];
 end endgenerate
 wire filtered_bit,filtered_valid;wire [15:0] filtered_x,filtered_y;
 component8_filter #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.INPUT_BORDER(4),.DYNAMIC_BORDER(1),.ALT_INPUT_BORDER(24),.REFINE_CANNY(1),.THIN_CANNY(!ORDINARY_NO_THIN),.DYNAMIC_THIN_BYPASS(ORDINARY_NO_THIN),.EXTRA_GUARD(REGIONAL),.EXTERNAL_HISTORY(EXTERNAL_STORE)) u_components(
  .clk(clk),.rst_n(rst_n),.select_alt_border(foreground_mode),.extra_guard(adaptive_enable),.bypass_thinning(adaptive_enable && !foreground_mode),.in_valid(foreground_mode ? pv:cv),.edge_class(foreground_mode ? pc:cc),
  .x_in(foreground_mode ? px:cx),.y_in(foreground_mode ? py:cy),.edge_out(filtered_bit),.edge_valid(filtered_valid),.x_out(filtered_x),.y_out(filtered_y),
  .hist_re(comp_re),.hist_we(comp_we),.hist_ra(comp_ra),.hist_wa(comp_wa),.hist_wdata(comp_data),.hist_rdata(comp_q));
 generate if(CLOSING)begin: closing_patch
  wire cb,cv;wire [15:0] cx,cy;
  binary_close3 #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.BORDER(12)) patch(.clk(clk),.rst_n(rst_n),.in_valid(filtered_valid && !foreground_mode),.in_bit(filtered_bit),.in_x(filtered_x),.in_y(filtered_y),.out_valid(cv),.out_bit(cb),.out_x(cx),.out_y(cy));
  assign edge_out=foreground_mode ? filtered_bit:cb;assign edge_valid=foreground_mode ? filtered_valid:cv;
  assign x_out=foreground_mode ? filtered_x:cx;assign y_out=foreground_mode ? filtered_y:cy;
 end else begin
  assign edge_out=filtered_bit;assign edge_valid=filtered_valid;assign x_out=filtered_x;assign y_out=filtered_y;
 end endgenerate
endmodule
`endif
