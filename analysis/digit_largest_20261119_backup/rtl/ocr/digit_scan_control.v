`ifndef DIGIT_SCAN_CONTROL_V
`define DIGIT_SCAN_CONTROL_V
//Offline scan of every saved clip frame. Prefer complete/high-confidence
//strings,then the weakest-digit margin,then total margin,then edge energy.
module digit_scan_control #(parameter MAX_DIGITS=10)(input wire clk,rst_n,start,cancel,frame_start,recording,
 input wire [8:0] saved_count,display_index,input wire display_valid,seek_ready,
 output wire seek_valid,output wire [8:0] seek_index,
 output reg active,busy,done,flush_frontend,output reg [3:0] status,
 output reg [8:0] progress,best_index,output reg [3:0] best_count,output reg [MAX_DIGITS*4-1:0] best_digits,
 output reg [MAX_DIGITS*44-1:0] best_boxes,
 output reg region_start,input wire region_done,region_overflow,input wire [3:0] region_count,input wire [MAX_DIGITS*44-1:0] region_boxes,
 output reg feature_start,output wire [43:0] feature_box,
 input wire class_done,class_accepted,input wire [3:0] class_digit,input wire [23:0] class_margin,frame_quality);
 localparam IDLE=0,REQUEST=1,WAIT_FRAME=2,SETTLE=3,REGIONS=4,WAIT_REGIONS=5,
 CHARACTERS=6,WAIT_CHAR=7,SCORE=8,NEXT_FRAME=9,FINAL_REQUEST=10,FINAL_WAIT=11;
 reg [3:0] state;reg [8:0] total,current;reg [2:0] settles;reg [3:0] digit_index,digit_count;
 wire [MAX_DIGITS*44-1:0] boxes=region_boxes;reg [MAX_DIGITS*4-1:0] digits;reg [23:0] minimum,best_minimum,quality,best_quality;
 reg [27:0] sum,best_sum;reg found;reg clean_frame,best_clean;reg [6:0] frame_budget;
 assign seek_valid=state==REQUEST || state==FINAL_REQUEST;
 assign seek_index=state==FINAL_REQUEST || state==FINAL_WAIT ? best_index:current;
 assign feature_box=boxes[digit_index*44+:44];
 wire higher_score=digit_count>best_count || (digit_count==best_count &&
  (minimum>best_minimum || (minimum==best_minimum && (sum>best_sum || (sum==best_sum && quality>best_quality)))));
 // Overflow can leave valid boxes. Keep them, but prefer clean frames on replay.
 wire better=!found || (clean_frame && !best_clean) || (clean_frame==best_clean && higher_score);
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin state<=IDLE;frame_budget<=0;total<=0;current<=0;settles<=0;digit_index<=0;digit_count<=0;digits<=0;minimum<=0;best_minimum<=0;quality<=0;best_quality<=0;sum<=0;best_sum<=0;found<=0;clean_frame<=0;best_clean<=0;active<=0;busy<=0;done<=0;flush_frontend<=0;status<=0;progress<=0;best_index<=0;best_count<=0;best_digits<=0;best_boxes<=0;region_start<=0;feature_start<=0;end
  else begin
   done<=0;region_start<=0;feature_start<=0;flush_frontend<=0;
   if(!busy || ((state==REQUEST || state==FINAL_REQUEST) && seek_ready))frame_budget<=0;
   else if(frame_start && frame_budget<127)frame_budget<=frame_budget+1'b1;
   case(state)
    IDLE:if(start)begin
     best_count<=0;best_digits<=0;best_boxes<=0;found<=0;progress<=0;best_index<=0;
     if(recording || saved_count==0)begin status<=recording ? 4'd6:4'd3;done<=1;active<=0;end
     else begin active<=1;busy<=1;status<=1;total<=saved_count>300 ? 9'd300:saved_count;current<=0;state<=REQUEST;end
    end
    REQUEST:if(seek_ready)state<=WAIT_FRAME;
    WAIT_FRAME:if(display_valid && display_index==current)begin settles<=2;state<=SETTLE;end
    SETTLE:if(!display_valid || display_index!=current)state<=WAIT_FRAME;
     else if(frame_start)begin if(settles==1)state<=REGIONS;else settles<=settles-1'b1;end
    REGIONS:begin region_start<=1;progress<=current+1'b1;state<=WAIT_REGIONS;end
    WAIT_REGIONS:if(region_done)begin
     if(region_count==0 || region_count>MAX_DIGITS)state<=NEXT_FRAME;
     else begin clean_frame<=!region_overflow;digit_count<=region_count;digit_index<=0;digits<=0;minimum<=24'hffffff;sum<=0;quality<=frame_quality;state<=CHARACTERS;end
    end
    CHARACTERS:begin feature_start<=1;state<=WAIT_CHAR;end
    WAIT_CHAR:if(class_done)begin
     if(!class_accepted || class_digit>9)state<=NEXT_FRAME;
     else begin
      digits[digit_index*4+:4]<=class_digit;if(class_margin<minimum)minimum<=class_margin;sum<=sum+class_margin;
      if(digit_index+1==digit_count)state<=SCORE;else begin digit_index<=digit_index+1'b1;state<=CHARACTERS;end
     end
    end
    SCORE:begin
     if(better)begin found<=1;best_clean<=clean_frame;best_index<=current;best_count<=digit_count;best_digits<=digits;best_boxes<=region_boxes;best_minimum<=minimum;best_sum<=sum;best_quality<=quality;end
     state<=NEXT_FRAME;
    end
    NEXT_FRAME:begin
     flush_frontend<=1;
     if(current+1>=total)begin
      if(found)state<=FINAL_REQUEST;
      else begin status<=4;busy<=0;active<=0;done<=1;state<=IDLE;end
     end else begin current<=current+1'b1;state<=REQUEST;end
    end
    FINAL_REQUEST:if(seek_ready)begin settles<=2;state<=FINAL_WAIT;end
    FINAL_WAIT:if(display_valid && display_index==best_index && frame_start)begin
     if(settles==1)begin status<=2;busy<=0;done<=1;state<=IDLE;end else settles<=settles-1'b1;
    end
   endcase
   // A failed DDR read or changed source invalidates the entire candidate.
   if(busy && state>=REGIONS && state<=SCORE && (!display_valid || display_index!=current))begin flush_frontend<=1;state<=NEXT_FRAME;end
   if(busy && frame_budget>=64)begin
    flush_frontend<=1;frame_budget<=0;
    if(state==FINAL_WAIT)begin status<=4;busy<=0;active<=0;best_count<=0;best_digits<=0;done<=1;state<=IDLE;end
    else state<=NEXT_FRAME;
   end
   if(cancel || (busy && recording))begin state<=IDLE;active<=0;busy<=0;flush_frontend<=1;status<=5;best_count<=0;best_digits<=0;end
  end
 end
endmodule
`endif
