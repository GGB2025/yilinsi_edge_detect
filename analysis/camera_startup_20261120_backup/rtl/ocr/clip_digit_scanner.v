`ifndef CLIP_DIGIT_SCANNER_V
`define CLIP_DIGIT_SCANNER_V
`include "digit_regions.v"
`include "digit_features.v"
`include "digit_component_features.v"
`include "digit_scan_control.v"
module clip_digit_scanner #(parameter WIDTH=1920,HEIGHT=1080,MAX_DIGITS=10)(
 input wire [15:0] store_q,output wire [6:0] store_ra,store_wa,output wire store_we,output wire [15:0] store_data,
 input wire clk,rst_n,start,cancel,frame_start,in_valid,ink,input wire [15:0] x,y,
 input wire native_mode,native_valid,native_split,
 input wire [8:0] saved_count,display_index,input wire display_valid,recording,seek_ready,
 input wire [23:0] frame_quality,output wire seek_valid,output wire [8:0] seek_index,
 output wire active,busy,done,output wire [3:0] status,best_count,
 output wire [8:0] progress,best_index,output wire [MAX_DIGITS*4-1:0] best_digits,
 output wire [MAX_DIGITS*44-1:0] best_boxes);
 wire rs,rd,ro,fs,fd,fv,md,ma,flush_;
 wire [3:0] feature,mdigit;
 wire [5:0] fi;
 wire [3:0] region_count,region_index;
 wire [43:0] region_box;
 wire [43:0] box;
 wire [23:0] confidence;
 wire frontend_reset=rst_n && active && !flush_;
 wire native_=native_mode===1'b1;
 wire split_native=native_ && native_split===1'b1;
 wire full_frame=native_ && !split_native;
 wire [10:0] roi_x=full_frame ? x[10:0]:split_native ? x-WIDTH/2:x-WIDTH/4;
 wire [10:0] roi_y=full_frame ? y[10:0]:y-HEIGHT/4;
 wire middle_rows=y>=HEIGHT/4 && y<3*HEIGHT/4;
 wire useful=in_valid && (full_frame ? (x<WIDTH && y<HEIGHT):
    middle_rows && (split_native ? (x>=WIDTH/2 && x<WIDTH):(x>=WIDTH/4 && x<3*WIDTH/4)));
 digit_regions #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.MAX_DIGITS(MAX_DIGITS)) regions(
  .clk(clk),.rst_n(frontend_reset),.start(rs),.frame_start(frame_start),
  .in_valid(useful),.ink(ink),.x(roi_x),.y(roi_y),.full_frame(full_frame),.done(rd),.overflow(ro),.count(region_count),
  .read_index(region_index),.read_box(region_box),
  .store_q(store_q),.store_ra(store_ra),.store_wa(store_wa),.store_we(store_we),.store_data(store_data));
 digit_features features(
  .clk(clk),.rst_n(frontend_reset),.start(fs),.frame_start(frame_start),.in_valid(useful),.ink(ink),
  .x(roi_x),.y(roi_y),.box(box),.done(fd),.feature_valid(fv),.feature_index(fi),.feature_value(feature));
 digit_component_features classify(
  .clk(clk),.rst_n(frontend_reset),.load(fv),.feature_index(fi),.feature_value(feature),.start(fd),
  .box(box),.done(md),.accepted(ma),.digit(mdigit),.margin(confidence));
 wire scan_seek;
 assign seek_valid=scan_seek && !native_;
 digit_scan_control #(.MAX_DIGITS(MAX_DIGITS)) control(
  .clk(clk),.rst_n(rst_n),.start(start),.cancel(cancel),.frame_start(frame_start),.recording(native_ ? 1'b0:recording),
  .saved_count(native_ ? 9'd1:saved_count),.display_index(native_ ? 9'd0:display_index),
  .display_valid(native_ ? native_valid:display_valid),.seek_ready(native_ ? 1'b1:seek_ready),
  .seek_valid(scan_seek),.seek_index(seek_index),.active(active),.busy(busy),.done(done),.flush_frontend(flush_),
  .status(status),.progress(progress),.best_index(best_index),.best_count(best_count),.best_digits(best_digits),.best_boxes(best_boxes),
  .region_start(rs),.region_done(rd),.region_overflow(ro),.region_count(region_count),.region_index(region_index),.region_box(region_box),.feature_start(fs),.feature_box(box),
  .class_done(md),.class_accepted(ma),.class_digit(mdigit),.class_margin(confidence),.frame_quality(frame_quality));
endmodule
`endif
