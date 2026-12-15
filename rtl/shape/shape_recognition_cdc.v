`ifndef SHAPE_RECOGNITION_CDC_V
`define SHAPE_RECOGNITION_CDC_V
`include "rtl/shape/edge_shape_detector.v"
// One outstanding request; result payload is held until the next completed job.
module shape_recognition_cdc #(parameter EXTERNAL_STACK=0,WIDTH=1920,HEIGHT=1080,BLOCK=24,WATCHDOG_CYCLES=140000000,FOREGROUND_MODE=0)(
 input wire stack_grant,input wire [15:0] stack_q,output wire [6:0] stack_ra,stack_wa,output wire stack_we,output wire [15:0] stack_data,
 input wire menu_clk,pixel_clk,rst_n,request,
 input wire frame_start,canny_active,edge_valid,edge_bit,input wire [15:0] edge_x,edge_y,
 output reg [2:0] menu_status,output reg menu_busy,
 output reg [11:0] menu_circle_radius_px,menu_rectangle_length_px,menu_rectangle_width_px,
 output reg pixel_box_valid,output reg [2:0] pixel_box_status,
 output reg [27:0] pixel_circle_box_grid,pixel_rectangle_box_grid,
 output wire [11:0] pixel_circle_radius_px,pixel_rectangle_length_px,pixel_rectangle_width_px);
 reg req,seen,ack;reg [2:0] payload;
 reg [11:0] radius_payload,length_payload,width_payload;
 assign pixel_circle_radius_px=radius_payload;
 assign pixel_rectangle_length_px=length_payload;
 assign pixel_rectangle_width_px=width_payload;
 (* async_reg="true" *)reg [2:0] req_sync,ack_sync;
 (* async_reg="true" *)reg [2:0] result_meta,result_sync;
 (* async_reg="true" *)reg [11:0] radius_meta,radius_sync,length_meta,length_sync,width_meta,width_sync;
 reg go;wire engine_busy,engine_done;wire [2:0] engine_status;
 wire [11:0] engine_radius_px,engine_length_px,engine_width_px;
 wire [27:0] engine_circle_box_grid,engine_rectangle_box_grid;
 edge_shape_detector #(.EXTERNAL_STACK(EXTERNAL_STACK),.WIDTH(WIDTH),.HEIGHT(HEIGHT),.BLOCK(BLOCK),.WATCHDOG_CYCLES(WATCHDOG_CYCLES),.FOREGROUND_MODE(FOREGROUND_MODE)) engine(
  .stack_grant(stack_grant),.stack_q(stack_q),.stack_ra(stack_ra),.stack_wa(stack_wa),.stack_we(stack_we),.stack_data(stack_data),
  .clk(pixel_clk),.rst_n(rst_n),.start(go),.frame_start(frame_start),.canny_active(canny_active),
  .edge_valid(edge_valid),.edge_bit(edge_bit),.edge_x(edge_x),.edge_y(edge_y),.busy(engine_busy),.done(engine_done),.status(engine_status),
  .circle_radius_px(engine_radius_px),.rectangle_length_px(engine_length_px),.rectangle_width_px(engine_width_px),
  .circle_box_grid(engine_circle_box_grid),.rectangle_box_grid(engine_rectangle_box_grid));
 always @(posedge menu_clk or negedge rst_n)begin
  if(!rst_n)begin
   req<=0;ack_sync<=0;result_meta<=0;result_sync<=0;menu_status<=0;menu_busy<=0;
   radius_meta<=0;radius_sync<=0;length_meta<=0;length_sync<=0;width_meta<=0;width_sync<=0;
   menu_circle_radius_px<=0;menu_rectangle_length_px<=0;menu_rectangle_width_px<=0;
  end
  else begin
   ack_sync<={ack_sync[1:0],ack};result_meta<=payload;result_sync<=result_meta;
   radius_meta<=radius_payload;radius_sync<=radius_meta;
   length_meta<=length_payload;length_sync<=length_meta;width_meta<=width_payload;width_sync<=width_meta;
   if(request && !menu_busy && req==ack_sync[2])begin req<=~req;menu_busy<=1;menu_status<=1;end
   else if(menu_busy && req==ack_sync[2])begin
    menu_busy<=0;menu_status<=result_sync;
    menu_circle_radius_px<=radius_sync;menu_rectangle_length_px<=length_sync;menu_rectangle_width_px<=width_sync;
   end
  end
 end
 always @(posedge pixel_clk or negedge rst_n)begin
  if(!rst_n)begin req_sync<=0;seen<=0;ack<=0;payload<=0;radius_payload<=0;length_payload<=0;width_payload<=0;go<=0;pixel_box_valid<=0;pixel_box_status<=0;pixel_circle_box_grid<=0;pixel_rectangle_box_grid<=0;end
  else begin
   req_sync<={req_sync[1:0],req};go<=0;
   if(req_sync[2]!=seen && !engine_busy)begin seen<=req_sync[2];go<=1;pixel_box_valid<=0;end
   if(engine_done)begin
    pixel_box_status<=engine_status;pixel_circle_box_grid<=engine_circle_box_grid;pixel_rectangle_box_grid<=engine_rectangle_box_grid;
    pixel_box_valid<=engine_status>=3 && engine_status<=5;
    payload<=engine_status;radius_payload<=engine_radius_px;length_payload<=engine_length_px;width_payload<=engine_width_px;ack<=seen;
   end
  end
 end
endmodule
`endif
