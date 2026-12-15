`include "shape_foreground_pipeline.v"
`include "shape_background_level.v"
`include "video_event_delay.v"
`include "selectable_edge_pipeline.v"
`include "regional_edge_video.v"
module demo_edge_video #(parameter WIDTH=1920,HEIGHT=1080,H_TOTAL=2132,REGIONAL=1)(
 input wire clk,rst_n,input wire [7:0] r,g,b,input wire in_hs,in_vs,in_de,
 input wire [10:0] high_threshold,input wire [1:0] display_mode,input wire canny_only,
 output wire display_sobel,
 output wire out_hs,out_vs,out_de,output wire [7:0] out_r,out_g,out_b,
 output wire ink_valid,ink_bit,output wire [15:0] ink_x,ink_y,
 output wire analysis_frame_start,analysis_canny,analysis_valid,analysis_edge,output wire [15:0] analysis_x,analysis_y,
 input wire algorithm_sobel,soft_ink,digit_view,digit_process,
 input wire split_layout,motion_layout,input wire [31:0] tile_score,input wire tile_ready,output wire [13:0] tile_index,output wire [6:0] tile_row,prefetch_row
);
 regional_edge_video #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.H_TOTAL(H_TOTAL)) impl(.*);
endmodule
