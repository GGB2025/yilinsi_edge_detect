`ifndef DIGIT_SCAN_CONTROL_V
`define DIGIT_SCAN_CONTROL_V
// Scan each ordered root once on the held camera frame. Publish the digit
// string and its boxes together when the scan is complete.
module digit_scan_control #(parameter MAX_DIGITS=10)(
 input wire clk,rst_n,start,cancel,frame_start,held_frame_valid,
 output reg busy,output reg [3:0] status,count,
 output wire [MAX_DIGITS*4-1:0] digits,output wire [MAX_DIGITS*44-1:0] boxes,
 output reg region_start,input wire region_done,region_overflow,input wire [3:0] region_count,
 output reg [3:0] region_index,input wire [43:0] region_box,
 output reg feature_start,output reg [43:0] feature_box,
 input wire class_done,class_accepted,input wire [3:0] class_digit);
 localparam IDLE=0,WAIT_FRAME=1,SETTLE=2,WAIT_REGIONS=3,LOAD_BOX=4,CHARACTER=5,WAIT_CHAR=6,RESULT=7;
 reg [2:0] state;
 reg first_vsync;
 reg [3:0] region_total,accepted_count;
 reg [6:0] frame_budget;
 wire accepted=state==WAIT_CHAR && class_done && class_accepted && class_digit<10;
 for(genvar k=0;k<MAX_DIGITS;k=k+1)begin: stored_results
  reg [43:0] box;
  reg [3:0] digit;
  always @(posedge clk)if(accepted && accepted_count==k)begin box<=feature_box;digit<=class_digit;end
  assign boxes[k*44+:44]=box;
  assign digits[k*4+:4]=k<count ? digit:4'd0;
 end
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
   state<=IDLE;first_vsync<=0;region_total<=0;accepted_count<=0;frame_budget<=0;
   busy<=0;status<=0;count<=0;region_start<=0;region_index<=0;feature_start<=0;feature_box<=0;
  end else begin
   region_start<=0;feature_start<=0;
   if(busy && frame_start)frame_budget<=frame_budget+1'b1;
   case(state)
    IDLE:if(start)begin
     first_vsync<=0;frame_budget<=0;count<=0;accepted_count<=0;
     busy<=1;status<=1;state<=WAIT_FRAME;
    end
    WAIT_FRAME:if(held_frame_valid)begin first_vsync<=0;state<=SETTLE;end
    SETTLE:if(!held_frame_valid)state<=WAIT_FRAME;
     else if(frame_start)begin
      first_vsync<=1;
      if(first_vsync)begin region_start<=1;state<=WAIT_REGIONS;end
     end
    WAIT_REGIONS:if(region_done)begin
     if(region_overflow || region_count==0 || region_count>MAX_DIGITS)state<=RESULT;
     else begin region_total<=region_count;region_index<=0;state<=LOAD_BOX;end
    end
    LOAD_BOX:begin feature_box<=region_box;state<=CHARACTER;end
    CHARACTER:begin feature_start<=1;state<=WAIT_CHAR;end
    WAIT_CHAR:if(class_done)begin
     if(accepted)accepted_count<=accepted_count+1'b1;
     if(region_index+1>=region_total)state<=RESULT;
     else begin region_index<=region_index+1'b1;state<=LOAD_BOX;end
    end
    RESULT:begin
     count<=accepted_count;status<=accepted_count==0 ? 4'd4:4'd2;busy<=0;state<=IDLE;
    end
    default:state<=IDLE;
   endcase
   if(busy && (frame_budget>=64 || (state>=WAIT_REGIONS && !held_frame_valid)))begin
    state<=IDLE;busy<=0;count<=0;status<=4;
   end
   if(cancel)begin state<=IDLE;busy<=0;count<=0;status<=0;end
  end
 end
endmodule
`endif
