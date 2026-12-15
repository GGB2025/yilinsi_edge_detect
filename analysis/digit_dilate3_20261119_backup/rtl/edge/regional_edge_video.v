`ifndef REGIONAL_EDGE_VIDEO_V
`define REGIONAL_EDGE_VIDEO_V
`include "edge_shared_store.v"


module regional_edge_video #(parameter WIDTH=1920,HEIGHT=1080,H_TOTAL=2132,TILE_W=80,TILE_H=45,ORDINARY_NO_THIN=1,CLOSING=1)(
 input wire clk,rst_n,input wire [7:0] r,g,b,input wire in_hs,in_vs,in_de,
 input wire [10:0] high_threshold,input wire [1:0] display_mode,input wire canny_only,
 input wire algorithm_sobel,soft_ink,digit_view,digit_process,
 input wire split_layout,motion_layout,input wire [31:0] tile_score,input wire tile_ready,output wire [13:0] tile_index,output wire [6:0] tile_row,prefetch_row,
 output wire display_sobel,
 output wire out_hs,out_vs,out_de,output wire [7:0] out_r,out_g,out_b,
 output wire ink_valid,ink_bit,output wire [15:0] ink_x,ink_y,
 output wire analysis_frame_start,analysis_canny,analysis_valid,analysis_edge,output wire [15:0] analysis_x,analysis_y
);
 wire [7:0] gray;wire gd,gh,gv;
 rgb2gray u_gray(.clk(clk),.rst_n(rst_n),.r(r),.g(g),.b(b),.de(in_de),.hsync(in_hs),.vsync(in_vs),.y(gray),.y_de(gd),.y_hsync(gh),.y_vsync(gv));
 reg gv_d,source_shape,source_sobel,source_digits,source_ocr;wire source_tile=1'b0;
 wire digits_requested=digit_view===1'b1;
 wire ocr_requested=digits_requested || digit_process===1'b1;
 wire foreground_requested=canny_only || ocr_requested;
 localparam [15:0] RAW_INK_BORDER=24,DIGIT_BORDER=26;
 wire [2:0] legacy_control;wire delay_overflow;
 video_event_delay #(.DELAY((CLOSING ? 15:13)*H_TOTAL),.SHORT_DELAY(7*H_TOTAL)) legacy_timing(.clk(clk),.rst_n(rst_n),.control_in({in_vs,in_hs,in_de}),.short_mode(algorithm_sobel===1'b1 && !foreground_requested),.control_out(legacy_control),.overflow(delay_overflow));

 reg lv_d,source_layout,source_adaptive,source_motion,source_soft_ink;
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin gv_d<=0;source_shape<=0;source_sobel<=0;source_digits<=0;source_ocr<=0;lv_d<=0;source_layout<=0;source_adaptive<=0;source_motion<=0;source_soft_ink<=0;end
  else begin
   gv_d<=gv;lv_d<=legacy_control[2];
   if(gv)begin source_sobel<=algorithm_sobel===1'b1 && !foreground_requested;source_shape<=foreground_requested;source_digits<=digits_requested;source_ocr<=ocr_requested;source_layout<=split_layout;source_adaptive<=!foreground_requested;source_motion<=motion_layout===1'b1;source_soft_ink<=soft_ink===1'b1;end
  end
 end
 reg [15:0] ix,iy;reg gd_d;reg [3:0] wb;reg [23:0] color_d;reg [79:0] color_pack;
 always @(posedge clk)begin color_d<={r,g,b};if(gd)color_pack<={color_d[23:19],color_d[15:10],color_d[7:3],color_pack[79:16]};end
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin ix<=0;iy<=0;gd_d<=0;wb<=0;end
  else begin
   gd_d<=gd;
   if(gv)begin ix<=0;iy<=0;wb<=0;end
   else begin if(gd)ix<=ix+1'b1;else ix<=0;if(gd_d && !gd)begin iy<=iy+1'b1;wb<=wb==(CLOSING ? 15:13) ? 0:wb+1'b1;end end
  end
 end
 wire [7:0] substrate;wire substrate_ready;
 shape_background_level #(.WIDTH(WIDTH),.HEIGHT(HEIGHT)) u_substrate(.clk(clk),.rst_n(rst_n),.frame_start(gv && !gv_d),
  .in_valid(gd && !source_tile),.gray(gray),.x(ix),.y(iy),.level(substrate),.ready(substrate_ready));
 wire [3:0] hr,hw;wire [63:0] hra,hwa;wire [81:0] hd,hq;
 wire cr,cw;wire [15:0] cra,cwa;wire [27:0] cd,cq;
 wire eb,ev;wire [15:0] ex,ey;
 wire processor_reset=rst_n && !gv && !source_tile;
 wire sv,sbit;wire [15:0] sx0,sy0;
 wire foreground_ink_valid,foreground_ink;
 wire [15:0] foreground_ink_x,foreground_ink_y;
 wire inside_panel=foreground_ink_y>=HEIGHT/4+RAW_INK_BORDER &&
  foreground_ink_y<3*HEIGHT/4-RAW_INK_BORDER &&
  (source_digits ? foreground_ink_x>=WIDTH/2+RAW_INK_BORDER &&
                   foreground_ink_x<WIDTH-RAW_INK_BORDER:
                   foreground_ink_x>=WIDTH/4 && foreground_ink_x<3*WIDTH/4);
 // Reuse the disabled component filter's line history during OCR.
 // Four previous rows plus the current sample form the vertical OR.
 reg dilation_valid,dilation_bit,dilation_row_ready;
 reg [15:0] dilation_x,dilation_y;
 reg [3:0] horizontal_ink;
 wire dilation_read=source_ocr && processor_reset && foreground_ink_valid;
 wire [3:0] next_rows={cq[2:0],dilation_bit};
 wire vertical_ink=|{cq[3:0],dilation_bit};
 always @(posedge clk or negedge processor_reset)begin
  if(!processor_reset)begin
   dilation_valid<=0;dilation_bit<=0;dilation_x<=0;dilation_y<=0;
   dilation_row_ready<=0;horizontal_ink<=0;
  end else begin
   dilation_valid<=dilation_read;
   if(dilation_read)begin
    dilation_x<=foreground_ink_x;dilation_y<=foreground_ink_y;
    dilation_bit<=foreground_ink && inside_panel;
    dilation_row_ready<=foreground_ink_y>=RAW_INK_BORDER+4;
   end
   if(dilation_valid)horizontal_ink<={horizontal_ink[2:0],vertical_ink};
   else horizontal_ink<=0;
  end
 end
 assign ink_x=dilation_x-16'd2;
 assign ink_y=dilation_y-16'd2;
 assign ink_bit=|{horizontal_ink,vertical_ink};
 // The classifier and right HDMI panel consume the exact same dilated bits.
 assign ink_valid=dilation_valid && dilation_row_ready &&
  dilation_x>=RAW_INK_BORDER+4 && dilation_x<WIDTH-RAW_INK_BORDER &&
  (!source_digits || (ink_x>=WIDTH/2+DIGIT_BORDER && ink_x<WIDTH-DIGIT_BORDER &&
   ink_y>=HEIGHT/4+DIGIT_BORDER && ink_y<3*HEIGHT/4-DIGIT_BORDER));
 wire render_valid=source_digits ? ink_valid:source_sobel ? sv:ev;
 wire render_bit=source_digits ? ink_bit:source_sobel ? sbit:eb;
 wire [15:0] render_x=source_digits ? ink_x:source_sobel ? sx0:ex;
 wire [15:0] render_y=source_digits ? ink_y:source_sobel ? sy0:ey;

 selectable_edge_pipeline #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.EXTERNAL_STORE(1),.REGIONAL(1),.ORDINARY_NO_THIN(ORDINARY_NO_THIN),.CLOSING(CLOSING)) u_pipeline(
  .ink_valid(foreground_ink_valid),.ink_bit(foreground_ink),.ink_x(foreground_ink_x),.ink_y(foreground_ink_y),
  .sobel_valid(sv),.sobel_edge(sbit),.sobel_x(sx0),.sobel_y(sy0),
  .clk(clk),.rst_n(processor_reset),.foreground_mode(source_shape),.soft_ink(source_soft_ink),.in_valid(gd && !source_tile),
  .gray_in(gray),.background_level(substrate),.high_thresh(high_threshold),.x_in(ix),.y_in(iy),
  .adaptive_enable(source_adaptive),.split_layout(source_layout),.tile_score(tile_score),.tile_ready(tile_ready),.tile_index(tile_index),.tile_row(tile_row),.prefetch_row(prefetch_row),
  .edge_out(eb),.edge_valid(ev),.x_out(ex),.y_out(ey),
  .store_re(hr),.store_we(hw),.store_ra(hra),.store_wa(hwa),.store_data(hd),.store_q(hq),
  .comp_re(cr),.comp_we(cw),.comp_ra(cra),.comp_wa(cwa),.comp_data(cd),.comp_q(cq));
 assign analysis_frame_start=gv && !gv_d;assign analysis_canny=!source_tile;
 assign analysis_valid=ev;assign analysis_edge=eb;assign analysis_x=ex;assign analysis_y=ey;
 localparam CG=WIDTH/5,EG=(WIDTH+15)/16;
 reg [15:0] rx,ry;reg [3:0] rb;reg ld_d;reg [1:0] mode;reg output_layout,output_adaptive,output_shape,output_motion,output_digits;
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin rx<=0;ry<=0;rb<=0;ld_d<=0;mode<=0;output_shape<=0;output_layout<=0;output_adaptive<=0;output_motion<=0;output_digits<=0;end
  else begin
   ld_d<=legacy_control[0];
   if(legacy_control[2] && !lv_d)begin mode<=source_digits ? 2'd2:display_mode;output_shape<=source_shape;output_digits<=source_digits;output_layout<=source_layout;output_adaptive<=source_adaptive;output_motion<=source_motion;end
   if(legacy_control[2])begin rx<=0;ry<=0;rb<=0;end
   else begin
    if(legacy_control[0])rx<=rx+1'b1;else rx<=0;
    if(ld_d && !legacy_control[0])begin ry<=ry+1'b1;rb<=rb==(CLOSING ? 15:13) ? 0:rb+1'b1;end
   end
  end
 end
 wire split=mode==2;wire [15:0] sx=rx;
 wire [15:0] color_ra=rb*CG+sx/5,color_wa=wb*CG+ix/5;
 wire color_we=rst_n && !source_tile && gd && ix%5==4;
 wire [79:0] color_data={color_d[23:19],color_d[15:10],color_d[7:3],color_pack[79:16]};wire [79:0] color_q;
 reg [15:0] edge_word,edge_address;reg edge_pending;
 // Reuse the left half of each packed edge row for the OCR mask of
 // row y+8. Sixteen half-width rows cover the existing RGB/control delay.
 localparam EDGE_COLUMN_BITS=$clog2(EG);
 localparam [EDGE_COLUMN_BITS-1:0] HALF_EDGE_WORDS=WIDTH/32;
 wire [EDGE_COLUMN_BITS-1:0] write_column=render_x[4+:EDGE_COLUMN_BITS];
 wire [EDGE_COLUMN_BITS-1:0] read_column=sx[4+:EDGE_COLUMN_BITS];
 wire [EDGE_COLUMN_BITS-1:0] mask_write_column=write_column-HALF_EDGE_WORDS;
 wire [EDGE_COLUMN_BITS-1:0] mask_read_column=read_column-HALF_EDGE_WORDS;
 wire [15:0] current_eaddr=render_y[2:0]*EG+
  ((source_digits && render_y[3]) ? mask_write_column:write_column);
 wire [15:0] updated_edge=(edge_pending && edge_address==current_eaddr ? edge_word:16'd0) | ({15'd0,render_bit}<<render_x[3:0]);
 wire ew=processor_reset && ((render_valid && render_x[3:0]==15) || (!render_valid && edge_pending));
 wire [15:0] ewa=render_valid ? current_eaddr:edge_address,ed=render_valid ? updated_edge:edge_word;
 wire [15:0] era=ry[2:0]*EG+((output_digits && ry[3]) ? mask_read_column:read_column);
 wire [15:0] eq;
 always @(posedge clk or negedge processor_reset)begin
  if(!processor_reset)begin edge_word<=0;edge_address<=0;edge_pending<=0;end
  else if(render_valid)begin edge_word<=updated_edge;edge_address<=current_eaddr;edge_pending<=render_x[3:0]!=15;end
  else edge_pending<=0;
 end
 edge_shared_store #(.WIDTH(WIDTH),.COLOR_BANKS(CLOSING ? 16:14)) memory(.clk(clk),.tile_mode(source_tile),
  .tile_we(1'b0),.tile_wa(16'd0),.tile_ra(16'd0),.tile_data(80'd0),.tile_q(),
  .color_we(color_we),.color_wa(color_wa),.color_ra(color_ra),.color_data(color_data),.color_q(color_q),
  .hr(hr),.hw(hw),.hra(hra),.hwa(hwa),.hd(hd),.hq(hq),
  .cr(source_ocr ? dilation_read:cr),.cw(source_ocr ? dilation_valid:cw),
  .cra(source_ocr ? foreground_ink_x:cra),.cwa(source_ocr ? dilation_x:cwa),
  .cd(source_ocr ? {24'd0,next_rows}:cd),.cq(cq),.ew(ew),.ewa(ewa),.era(era),.ed(ed),.eq(eq));
 reg lh,lv,ld,interior,interior_pair,left,panel_valid;reg [2:0] color_index;reg [3:0] edge_index;
 wire [15:0] border=output_digits ? DIGIT_BORDER:output_shape ? 31:output_adaptive ? (CLOSING ? 14:12):11;
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin lh<=0;lv<=0;ld<=0;interior<=0;interior_pair<=0;left<=0;panel_valid<=0;color_index<=0;edge_index<=0;end
  else begin
   lh<=legacy_control[1];lv<=legacy_control[2];ld<=legacy_control[0];left<=rx<WIDTH/2;
   color_index<=sx%5;edge_index<=sx[3:0];
   panel_valid<=!output_layout || (ry>=HEIGHT/4 && ry<3*HEIGHT/4);

   interior<=legacy_control[0] && sx>=border && sx<WIDTH-border && ry>=border && ry<HEIGHT-border && (!output_layout ||
    (ry>=HEIGHT/4+border && ry<3*HEIGHT/4-border &&
     (sx<WIDTH/2 ? sx<WIDTH/2-border:sx>=WIDTH/2+border)));
   interior_pair<=legacy_control[0] && (sx^16'd1)>=border && (sx^16'd1)<WIDTH-border && ry>=border && ry<HEIGHT-border && (!output_layout ||
    (ry>=HEIGHT/4+border && ry<3*HEIGHT/4-border &&
     (sx<WIDTH/2 ? sx<WIDTH/2-border:sx>=WIDTH/2+border)));
  end
 end
 // Break RAM -> packed-pixel select -> grayscale arithmetic -> HDMI OSD.
 // The RGB value and its edge/timing metadata advance together by one clock.
 wire [15:0] selected_rgb565=color_q>>(color_index*16);
 reg [15:0] rgb565;reg lh2,lv2,ld2,left2,edge2,panel2,layout2,motion2,digits2;reg [1:0] mode2;
 wire [23:0] rgb={rgb565[15:11],rgb565[15:13],rgb565[10:5],rgb565[10:9],rgb565[4:0],rgb565[4:2]};
 wire [15:0] gray_sum=rgb[23:16]*16'd77+rgb[15:8]*16'd150+rgb[7:0]*16'd29;
 wire edge_on=interior && eq[edge_index];
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin rgb565<=0;lh2<=0;lv2<=0;ld2<=0;left2<=0;edge2<=0;panel2<=0;layout2<=0;mode2<=0;motion2<=0;digits2<=0;end
  else begin rgb565<=selected_rgb565;lh2<=lh;lv2<=lv;ld2<=ld;left2<=left;edge2<=edge_on;panel2<=panel_valid;layout2<=output_layout;mode2<=mode;motion2<=output_motion;digits2<=output_digits;end
 end
 wire [7:0] binary=edge2 ? 255:0;
 wire overlay=mode2==3 && edge2,show_edge=mode2==1 || (mode2==2 && !left2),show_gray=mode2==2 && left2 && !motion2 && !digits2;
 wire [7:0] displayed_binary=motion2 ? {8{gray_sum[15]}}:binary;
 wire [23:0] legacy_rgb=overlay ? 24'hff0000:show_edge ? {3{displayed_binary}}:show_gray ? {3{gray_sum[15:8]}}:rgb;
 assign display_sobel=source_sobel;
 assign out_hs=lh2;assign out_vs=lv2;assign out_de=ld2;
 wire layout_matches=(mode2==2 ? layout2:mode2==0 || !layout2) && (!motion2 || mode2==2);
 assign {out_r,out_g,out_b}=!ld2 || !panel2 || !layout_matches ? 24'd0:legacy_rgb;
endmodule
`endif
