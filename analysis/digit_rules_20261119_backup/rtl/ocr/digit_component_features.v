`ifndef DIGIT_COMPONENT_FEATURES_V
`define DIGIT_COMPONENT_FEATURES_V
// The 8x8 bins summarize one labeled component. Classification uses
// enclosed background, cross sections and aspect ratio, without a glyph ROM.
module digit_component_features(
 input wire clk,rst_n,load,input wire [5:0] feature_index,
 input wire [3:0] feature_value,input wire start,input wire [43:0] box,
 output reg done,accepted,output reg [3:0] digit,output reg [23:0] margin);
 localparam IDLE=0,OUTSIDE=1,DECIDE=2;
 reg [1:0] state;
 reg [63:0] ink,open_area;
 reg [5:0] rounds;
 localparam [63:0] PERIMETER=64'hff818181818181ff;
 wire [63:0] spread=open_area | (open_area<<8) | (open_area>>8) |
                    ((open_area & 64'h7f7f7f7f7f7f7f7f)<<1) |
                    ((open_area & 64'hfefefefefefefefe)>>1);
 wire [63:0] expanded=spread & ~ink;
 wire [63:0] holes=~(ink|open_area);
 wire upper_hole=|holes[31:0],lower_hole=|holes[63:32];
 wire upper_loop=|holes[23:8],lower_loop=|holes[55:40];
 wire middle_pass=|(holes[31:24]&holes[39:32]);
 function [3:0] population(input [7:0] row_);
  integer j;
  begin population=0;for(j=0;j<8;j=j+1)population=population+row_[j];end
 endfunction
 wire [3:0] top_span=population(ink[7:0]);
 wire [3:0] bottom_span=population(ink[63:56]);
 wire [4:0] middle_span={1'b0,population(ink[31:24])}+{1'b0,population(ink[39:32])};
 wire upper_left=|(ink[23:8]&16'h0707);
 wire long_tail=bottom_span<=3 && population(ink[55:48])<=3;
 wire crossbar=population(ink[31:24])>=6 || population(ink[39:32])>=6 ||
               population(ink[47:40])>=6;
 wire [3:0] upper_span=top_span>population(ink[15:8]) ? top_span:population(ink[15:8]);
 wire upper_right=|(ink[23:8]&16'he0e0);
 wire [11:0] width_={1'b0,box[21:11]}-{1'b0,box[10:0]}+1'b1;
 wire [11:0] height_={1'b0,box[43:33]}-{1'b0,box[32:22]}+1'b1;
 reg [3:0] guess;
 reg [7:0] confidence;
 always @(*)begin
  confidence=90;
  if(upper_span>=6 && bottom_span<=3 && middle_span<=7 && !upper_hole && !lower_hole)begin guess=7;confidence=190;end
  else if({width_,2'b00}<={2'd0,height_} && !upper_hole && !lower_hole)begin guess=1;confidence=210;end
  else if(upper_loop && lower_loop && !middle_pass)begin guess=8;confidence=220;end
  else if(upper_loop && lower_loop)begin guess=0;confidence=230;end
  else if(long_tail && crossbar && top_span<=5)begin guess=4;confidence=185;end
  else if(lower_loop && !upper_loop)begin guess=6;confidence=210;end
  else if(top_span>=6 && bottom_span<=3 && middle_span<=7 && !upper_left)
   begin guess=7;confidence=190;end
  else if(upper_loop && !lower_loop)begin
   if(top_span<=4 && middle_span>=10 && bottom_span<=4 && upper_left)
    begin guess=4;confidence=165;end
   else begin guess=9;confidence=195;end
  end else if(top_span>=6 && bottom_span<=3 && middle_span<=7)begin guess=7;confidence=190;end
  else if(bottom_span>=7 && middle_span<=8)begin guess=2;confidence=190;end
  else if(middle_span>=10 && bottom_span<=4)begin guess=4;confidence=135;end
  else if(population(ink[15:8])>=5 && population(ink[23:16])>=5 && upper_left)begin guess=5;confidence=160;end
  else if(middle_span>=8 || (upper_right && bottom_span>=4))begin guess=3;confidence=140;end
  else if(bottom_span>top_span)guess=2;
  else if(bottom_span<=3)guess=7;
  else guess=3;
 end
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin state<=IDLE;ink<=0;open_area<=0;rounds<=0;done<=0;accepted<=0;digit<=0;margin<=0;end
  else begin
   done<=0;
   case(state)
    IDLE:begin
     if(load)ink[feature_index]<=feature_value!=0;
     if(start)begin
      // Last cell and start may arrive together.
      open_area<=PERIMETER;rounds<=0;state<=OUTSIDE;
     end
    end
    OUTSIDE:begin
     if(rounds==0)open_area<=PERIMETER & ~ink;else open_area<=expanded;
     rounds<=rounds+1'b1;
     if(rounds!=0 && (expanded==open_area || rounds==63))state<=DECIDE;
    end
    DECIDE:begin
     accepted<=|ink;digit<=guess;margin<={16'd0,confidence};done<=1;state<=IDLE;
    end
    default:state<=IDLE;
   endcase
  end
 end
endmodule
`endif
