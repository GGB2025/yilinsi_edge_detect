`ifndef CAMERA_DIGIT_SCANNER_V
`define CAMERA_DIGIT_SCANNER_V
`include "digit_regions.v"
`include "digit_features.v"
`include "digit_component_features.v"
`include "digit_scan_control.v"

module camera_digit_scanner #(parameter WIDTH=1920,HEIGHT=1080,MAX_DIGITS=10)(
 input wire [15:0] store_q,output wire [6:0] store_ra,store_wa,
 output wire store_we,output wire [15:0] store_data,
 input wire clk,rst_n,start,cancel,frame_start,in_valid,ink,held_frame_valid,
 input wire [15:0] x,y,
 output wire busy,output wire [3:0] status,count,
 output wire [MAX_DIGITS*4-1:0] digits,output wire [MAX_DIGITS*44-1:0] boxes);
 wire rs,rd,ro,fs,fd,fv,md,ma;
 wire [3:0] feature,mdigit,region_count,region_index;
 wire [5:0] feature_index;
 wire [43:0] region_box,feature_box;
 wire frontend_reset=rst_n && busy;
 wire [10:0] roi_x=x-WIDTH/2,roi_y=y-HEIGHT/4;
 wire useful=in_valid && x>=WIDTH/2 && x<WIDTH && y>=HEIGHT/4 && y<3*HEIGHT/4;
 digit_regions #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.MAX_DIGITS(MAX_DIGITS)) regions(
  .clk(clk),.rst_n(frontend_reset),.start(rs),.frame_start(frame_start),
  .in_valid(useful),.ink(ink),.x(roi_x),.y(roi_y),
  .full_frame(1'b0),.done(rd),.overflow(ro),.count(region_count),
  .read_index(region_index),.read_box(region_box),
  .store_q(store_q),.store_ra(store_ra),.store_wa(store_wa),.store_we(store_we),.store_data(store_data));
 digit_features features(
  .clk(clk),.rst_n(frontend_reset),.start(fs),.frame_start(frame_start),.in_valid(useful),.ink(ink),
  .x(roi_x),.y(roi_y),.box(feature_box),.done(fd),.feature_valid(fv),.feature_index(feature_index),.feature_value(feature));
 digit_component_features classify(
  .clk(clk),.rst_n(frontend_reset),.load(fv),.feature_index(feature_index),.feature_value(feature),.start(fd),
  .box(feature_box),.done(md),.accepted(ma),.digit(mdigit),.margin());
 digit_scan_control #(.MAX_DIGITS(MAX_DIGITS)) control(
  .clk(clk),.rst_n(rst_n),.start(start),.cancel(cancel),.frame_start(frame_start),.held_frame_valid(held_frame_valid),
  .busy(busy),.status(status),.count(count),.digits(digits),.boxes(boxes),
  .region_start(rs),.region_done(rd),.region_overflow(ro),.region_count(region_count),
  .region_index(region_index),.region_box(region_box),.feature_start(fs),.feature_box(feature_box),
  .class_done(md),.class_accepted(ma),.class_digit(mdigit));
endmodule
`endif
