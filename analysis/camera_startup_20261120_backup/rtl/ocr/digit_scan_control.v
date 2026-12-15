`ifndef DIGIT_SCAN_CONTROL_V
`define DIGIT_SCAN_CONTROL_V
// Visit each ordered component once on the held frame. For replay, prefer
// the frame with more decoded components, then confidence and sharpness.
module digit_scan_control #(parameter MAX_DIGITS=10)(input wire clk,rst_n,start,cancel,frame_start,recording,
 input wire [8:0] saved_count,display_index,input wire display_valid,seek_ready,
 output wire seek_valid,output wire [8:0] seek_index,
 output reg active,busy,done,flush_frontend,output reg [3:0] status,
 output reg [8:0] progress,best_index,output reg [3:0] best_count,output reg [MAX_DIGITS*4-1:0] best_digits,
 output wire [MAX_DIGITS*44-1:0] best_boxes,
 output reg region_start,input wire region_done,region_overflow,input wire [3:0] region_count,
 output reg [3:0] region_index,input wire [43:0] region_box,
 output reg feature_start,output reg [43:0] feature_box,
 input wire class_done,class_accepted,input wire [3:0] class_digit,input wire [23:0] class_margin,frame_quality);
 localparam IDLE=0,REQUEST=1,WAIT_FRAME=2,SETTLE=3,REGIONS=4,WAIT_REGIONS=5,
            LOAD_BOX=6,CHARACTERS=7,WAIT_CHAR=8,SCORE=9,STORE_BOXES=10,
            NEXT_FRAME=11,FINAL_REQUEST=12,FINAL_WAIT=13;
 reg [3:0] state;
 reg [8:0] total,current;
 reg [2:0] settles;
 reg [6:0] frame_budget;
 reg [3:0] total_regions,write_slot,accepted_count;
 reg [MAX_DIGITS-1:0] accepted_regions;
 reg [MAX_DIGITS*4-1:0] digits;
 reg [7:0] weakest,best_weakest;
 reg [11:0] score_sum,best_sum;
 reg [23:0] quality,best_quality;
 reg found;
 wire [7:0] confidence=class_margin[7:0];
 wire better=accepted_count>best_count || (accepted_count==best_count &&
  (weakest>best_weakest || (weakest==best_weakest &&
  (score_sum>best_sum || (score_sum==best_sum && quality>best_quality)))));
 assign seek_valid=state==REQUEST || state==FINAL_REQUEST;
 assign seek_index=state==FINAL_REQUEST || state==FINAL_WAIT ? best_index:current;
 wire save_box=state==STORE_BOXES && accepted_regions[region_index];
 for(genvar k=0;k<MAX_DIGITS;k=k+1)begin: stored_boxes
  reg [43:0] value;
  always @(posedge clk)if(save_box && write_slot==k)value<=region_box;
  assign best_boxes[k*44+:44]=value;
 end

 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
   state<=IDLE;frame_budget<=0;total<=0;current<=0;settles<=0;
   region_index<=0;total_regions<=0;write_slot<=0;accepted_count<=0;accepted_regions<=0;digits<=0;
   weakest<=0;best_weakest<=0;score_sum<=0;best_sum<=0;quality<=0;best_quality<=0;found<=0;
   active<=0;busy<=0;done<=0;flush_frontend<=0;status<=0;progress<=0;
   best_index<=0;best_count<=0;best_digits<=0;region_start<=0;feature_start<=0;feature_box<=0;
  end else begin
   done<=0;region_start<=0;feature_start<=0;flush_frontend<=0;
   if(!busy || ((state==REQUEST || state==FINAL_REQUEST) && seek_ready))frame_budget<=0;
   else if(frame_start && frame_budget<127)frame_budget<=frame_budget+1'b1;
   case(state)
    IDLE:if(start)begin
     best_count<=0;best_digits<=0;found<=0;progress<=0;best_index<=0;
     if(recording || saved_count==0)begin status<=recording ? 4'd6:4'd3;done<=1;active<=0;end
     else begin active<=1;busy<=1;status<=1;total<=saved_count>300 ? 9'd300:saved_count;current<=0;state<=REQUEST;end
    end
    REQUEST:if(seek_ready)state<=WAIT_FRAME;
    WAIT_FRAME:if(display_valid && display_index==current)begin settles<=2;state<=SETTLE;end
    SETTLE:if(!display_valid || display_index!=current)state<=WAIT_FRAME;
     else if(frame_start)begin if(settles==1)state<=REGIONS;else settles<=settles-1'b1;end
    REGIONS:begin region_start<=1;progress<=current+1'b1;state<=WAIT_REGIONS;end
    WAIT_REGIONS:if(region_done)begin
     // Missing runs could turn a single character into several labels.
     if(region_overflow || region_count==0 || region_count>MAX_DIGITS)state<=NEXT_FRAME;
     else begin
      total_regions<=region_count;region_index<=0;accepted_count<=0;accepted_regions<=0;digits<=0;
      weakest<=8'hff;score_sum<=0;quality<=frame_quality;state<=LOAD_BOX;
     end
    end
    LOAD_BOX:begin feature_box<=region_box;state<=CHARACTERS;end
    CHARACTERS:begin feature_start<=1;state<=WAIT_CHAR;end
    WAIT_CHAR:if(class_done)begin
     if(class_accepted && class_digit<10)begin
      accepted_regions[region_index]<=1;
      digits[accepted_count*4+:4]<=class_digit;accepted_count<=accepted_count+1'b1;
      if(confidence<weakest)weakest<=confidence;
      score_sum<=score_sum+{4'd0,confidence};
     end
     if(region_index+1>=total_regions)state<=SCORE;
     else begin region_index<=region_index+1'b1;state<=LOAD_BOX;end
    end
    SCORE:if(display_valid && display_index==current && accepted_count!=0 && (!found || better))begin
     found<=1;best_index<=current;best_count<=accepted_count;best_digits<=digits;
     best_weakest<=weakest;best_sum<=score_sum;best_quality<=quality;
     region_index<=0;write_slot<=0;state<=STORE_BOXES;
    end else state<=NEXT_FRAME;
    STORE_BOXES:begin
     // Keep boxes aligned with the compressed string when a region was rejected.
     if(save_box)write_slot<=write_slot+1'b1;
     if(region_index+1>=total_regions)state<=NEXT_FRAME;
     else region_index<=region_index+1'b1;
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
    default:state<=IDLE;
   endcase
   if(busy && state>=REGIONS && state<SCORE && (!display_valid || display_index!=current))begin
    flush_frontend<=1;state<=NEXT_FRAME;
   end
   if(busy && frame_budget>=64 && state!=STORE_BOXES && state!=NEXT_FRAME)begin
    flush_frontend<=1;frame_budget<=0;
    if(state==FINAL_WAIT)begin status<=4;busy<=0;active<=0;best_count<=0;best_digits<=0;done<=1;state<=IDLE;end
    else state<=NEXT_FRAME;
   end
   if(cancel || (busy && recording))begin
    state<=IDLE;active<=0;busy<=0;flush_frontend<=1;status<=5;best_count<=0;best_digits<=0;
   end
  end
 end
endmodule
`endif
