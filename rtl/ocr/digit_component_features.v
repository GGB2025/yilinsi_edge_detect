`ifndef DIGIT_COMPONENT_FEATURES_V
`define DIGIT_COMPONENT_FEATURES_V
// Classify a connected component by its holes and the shape of its strokes.
module digit_component_features(
 input wire clk,rst_n,load,input wire [5:0] feature_index,
 input wire [3:0] feature_value,input wire start,input wire [43:0] box,
 output reg done,accepted,output reg [3:0] digit,output reg [23:0] margin);
 localparam IDLE=0,OUTSIDE=1,MEASURE=2,DESCRIBE=3,DECIDE=4,RESOLVE=5;
 reg [2:0] state;
 reg [63:0] ink,open_area;
 reg [5:0] rounds;
 reg sparse_mode;
 localparam [63:0] PERIMETER=64'hff818181818181ff;
 wire [63:0] spread=open_area | (open_area<<8) | (open_area>>8) |
                    ((open_area & 64'h7f7f7f7f7f7f7f7f)<<1) |
                    ((open_area & 64'hfefefefefefefefe)>>1);
 wire [63:0] expanded=spread & ~ink;
 wire [63:0] holes=~(ink|open_area);

 function [3:0] population(input [7:0] bits);
  integer j;
  begin population=0;for(j=0;j<8;j=j+1)population=population+bits[j];end
 endfunction
 function [3:0] largest(input [3:0] a,b);
  begin largest=a>b ? a:b;end
 endfunction
 function [3:0] smallest(input [3:0] a,b);
  begin smallest=a<b ? a:b;end
 endfunction
 function [3:0] first_column(input [7:0] bits);
  integer j;
  begin first_column=7;for(j=7;j>=0;j=j-1)if(bits[j])first_column=j;end
 endfunction
 function [3:0] last_column(input [7:0] bits);
  integer j;
  begin last_column=0;for(j=0;j<8;j=j+1)if(bits[j])last_column=j;end
 endfunction
 wire [11:0] width_={1'b0,box[21:11]}-{1'b0,box[10:0]}+1'b1;
 wire [11:0] height_={1'b0,box[43:33]}-{1'b0,box[32:22]}+1'b1;
 reg [3:0] row_count[0:7],left_column[0:7],right_column[0:7];
 reg [7:0] horizontal_bar;
 wire [31:0] left_profile,right_profile;
 for(genvar i=0;i<8;i=i+1)begin: rows
  wire [7:0] cells=ink[8*i+:8];
  wire [7:0] horizontal_run=cells & (cells>>1) & (cells>>2) & (cells>>3);
  always @(posedge clk)if(state==MEASURE)begin
   row_count[i]<=population(cells);
   left_column[i]<=first_column(cells);
   right_column[i]<=last_column(cells);
   horizontal_bar[i]<=|horizontal_run;
  end
  assign left_profile[4*i+:4]=left_column[i];
  assign right_profile[4*i+:4]=4'd7-right_column[i];
 end
 reg top_loop,bottom_loop,through_middle,has_hole;
 reg sparse_top_loop,sparse_bottom_loop,sparse_upper_left,sparse_upper_right;
 reg narrow,half_width,moderate_width,quarter_width;
 reg [3:0] left_two,left_three,right_two;
 reg [4:0] shoulder_left,shoulder_right;
 wire [3:0] row5_left=left_column[5],row5_right=right_column[5];
 wire [3:0] row3_right=right_column[3],row7_right=right_column[7],row7_left=left_column[7];
 wire [3:0] row1_left=left_column[1],row2_left=left_column[2],row3_left=left_column[3];
 wire [3:0] row4_left=left_column[4],row6_left=left_column[6];
 wire [3:0] row1_right=right_column[1],row2_right=right_column[2];
 wire [3:0] row4_right=right_column[4],row6_right=right_column[6];
 reg lower_left,open_crossbar;
 always @(posedge clk)if(state==MEASURE)begin
  top_loop<=|holes[31:8];bottom_loop<=|holes[55:32];
  through_middle<=|(holes[31:24]&holes[39:32]);has_hole<=|holes;
  sparse_top_loop<=|holes[23:8];sparse_bottom_loop<=|holes[55:40];
  sparse_upper_left<=|(ink[23:8]&16'h0707);sparse_upper_right<=|(ink[23:8]&16'he0e0);
  narrow<=width_*17'd20<=height_*17'd9;
  half_width<={width_,1'b0}<{1'b0,height_};
  moderate_width<=width_*14'd3<={1'b0,height_,1'b0};
  quarter_width<={width_,2'b00}<={2'd0,height_};
  left_two<=population({4'd0,ink[19:16]});
  left_three<=population({5'd0,ink[18:16]});
  right_two<=population({4'd0,ink[23:20]});
  shoulder_left<={1'b0,population({4'd0,ink[11:8]})}+population({4'd0,ink[19:16]});
  shoulder_right<={1'b0,population({4'd0,ink[15:12]})}+population({4'd0,ink[23:20]});
  lower_left<=|ink[42:40];
  open_crossbar<=(|ink[18:16]) && (|ink[23:22]);
 end

 wire [3:0] top=largest(row_count[0],row_count[1]);
 wire [3:0] bottom=largest(row_count[5],largest(row_count[6],row_count[7]));
 wire [3:0] late_bar=largest(row_count[4],row_count[5]);
 wire [3:0] mid_bar=largest(late_bar,largest(row_count[2],row_count[3]));
 wire [3:0] mid_upper=largest(row_count[2],largest(row_count[3],row_count[4]));
 wire [3:0] mid_min=smallest(row_count[2],smallest(row_count[3],row_count[4]));
 wire [3:0] heaviest=largest(top,largest(mid_bar,bottom));
 wire [3:0] lightest=smallest(smallest(row_count[0],row_count[1]),
   smallest(mid_min,smallest(row_count[5],smallest(row_count[6],row_count[7]))));
 wire [5:0] upper={2'b00,row_count[0]}+row_count[1]+row_count[2];
 wire [5:0] lower={2'b00,row_count[5]}+row_count[6]+row_count[7];
 wire [4:0] tail={1'b0,row_count[6]}+row_count[7];
 wire [4:0] middle_count={1'b0,row_count[3]}+row_count[4];
 wire lower_bow=(row5_right>row3_right && row5_right>row7_right) ||
                 {1'b0,row5_left}>={1'b0,row7_left}+5'd3;
 wire hooked_left=(left_two>=2 && right_two==0) ||
   (left_three>=2 && {1'b0,left_two}+5'd1>=right_two && lower_bow);

 // Latch the stroke tests before the final priority encoder.
 reg cross_with_stem,straight_stem,small_stem,loop_with_tail,two_lobes,rounded_head;
 reg head_and_tail,round_base,flat_top,hooked_top,flat_base;
 reg light_base,thin_top,low_crossbar,wide_bottom,bowed_right;
 always @(posedge clk)if(state==DESCRIBE)begin
  cross_with_stem<=tail<=6 && !(lower_bow && tail>=6 && row_count[5]<5) &&
   ((late_bar>=5 && {1'b0,late_bar}>={1'b0,top}+5'd2) ||
    (mid_bar>=5 && {1'b0,mid_bar}>={1'b0,top}+5'd2 && top<=4 && upper<=12) ||
    (row_count[2]>=4 && top<=3 && open_crossbar));
  straight_stem<=narrow && !has_hole && {1'b0,heaviest}<={1'b0,lightest}+5'd2 &&
                 (lightest>=2 || heaviest<=1);
  small_stem<=narrow && !has_hole &&
              ({1'b0,heaviest}<={1'b0,lightest}+5'd3 || quarter_width);
  rounded_head<=top_loop && !bottom_loop && row_count[1]>=4 && row_count[2]>=4 &&
                upper>=13 && !lower_left;
  loop_with_tail<=tail<=7 && (upper>=lower+6'd2 || half_width);
  two_lobes<=tail>=6 && upper+6'd4>=lower;
  head_and_tail<=tail<=7 && row_count[2]>=4 && (row_count[1]>=3 || row_count[3]>=4) &&
                 upper>=lower+6'd5 && !lower_bow;
  round_base<=moderate_width && lower_left && lower>=upper+6'd4 &&
   ((top<=4 && row_count[2]<=4 && largest(late_bar,row_count[6])>=5) ||
    (top<=4 && lower>=upper+6'd6));
  flat_top<=tail<=7 && (top>=3 || (top>=2 && mid_upper<=2)) &&
            lower+6'd2<=upper && mid_upper<=5 && !lower_bow;
  hooked_top<=hooked_left || {1'b0,shoulder_left}>={1'b0,shoulder_right}+6'd3;
  flat_base<=(largest(row_count[6],row_count[7])>=6 ||
             (row_count[5]>=6 && row_count[6]>=5)) &&
            mid_min<=4 && {1'b0,shoulder_left}<={1'b0,shoulder_right}+6'd1 &&
            (row5_left<=3 || !lower_bow);
  light_base<=moderate_width && lower_left && top<=4 && bottom>=5 && lower>=upper+6'd2;
  thin_top<=tail<=6 && top>=3 && lower<=upper && !lower_bow;
  low_crossbar<=largest(row_count[3],row_count[4])>=5 && tail<=6 && !lower_bow;
  wide_bottom<={1'b0,bottom}>={1'b0,top}+5'd3 && row5_left<=3 &&
               {1'b0,shoulder_left}<={1'b0,shoulder_right}+6'd1 && !lower_bow;
  bowed_right<=lower_bow && !lower_left;
 end

 // Trace the left and right stroke edges across the normalized component.
 // Use only populated rows so that a missing stroke cannot look like an edge.
 wire contour_valid=(row_count[1]!=0) && (row_count[2]!=0) && (row_count[3]!=0) &&
                    (row_count[4]!=0) && (row_count[5]!=0) && (row_count[6]!=0) &&
                    (row_count[7]!=0);
 wire [3:0] waist_left=smallest(row3_left,row4_left);
 wire [3:0] base_left=smallest(row6_left,row7_left);
 wire [3:0] lower_leftmost=smallest(row5_left,base_left);
 wire [3:0] right_arc=largest(row4_right,largest(row5_right,row6_right));
 wire two_descends_left={1'b0,waist_left}>={1'b0,base_left}+5'd2 && row6_left<=row3_left;
 wire two_wide_foot=bottom>=6 && {1'b0,bottom}>={1'b0,row_count[3]}+5'd3;
 wire two_thin_diagonal=bottom>=5 && smallest(row_count[3],row_count[4])<=2 &&
                        row3_left>=3 && row4_left>=3;
 wire two_raised_foot=row_count[4]>=5 && row_count[3]<=3 && row3_left>=3 &&
                      row4_right>row3_right;
 wire five_left_hook=row2_left<=2 && {1'b0,row3_left}<={1'b0,row2_left}+5'd1 &&
                     {1'b0,row4_left}>={1'b0,row2_left}+5'd3 &&
                     (row2_right<=5 || left_two>=right_two) &&
                     (row_count[3]<=6 || shoulder_left>=shoulder_right);
 wire three_upper_arc=shoulder_left<shoulder_right && left_two<=right_two &&
                       {1'b0,waist_left}<={1'b0,lower_leftmost}+5'd1 && row_count[4]<=4;
 wire three_thin_arc=row1_left>row2_left && row1_right>row2_right &&
                      row3_left>=row2_left && row_count[1]<=3 &&
                      row_count[6]<=3 && row_count[7]<=2;
 reg contour_two,contour_three,contour_five;
 always @(posedge clk)if(state==DESCRIBE)begin
  contour_two<=contour_valid && two_descends_left &&
               (two_wide_foot || two_thin_diagonal || two_raised_foot);
  contour_five<=contour_valid && five_left_hook;
  contour_three<=contour_valid && {1'b0,right_arc}>={1'b0,row7_right}+5'd2 &&
                 right_arc>row2_right && (three_upper_arc || three_thin_arc);
 end

 // Each profile is an inset from its open side. An opening must retreat
 // inward and return toward that side. The shallower rim bounds its depth.
 function [3:0] opening_depth(input [31:0] profile,input integer first_band,apex,last_band);
  integer band;
  reg [3:0] earlier_rim,later_rim,rim,center;
  begin
   earlier_rim=7;later_rim=7;
   for(band=0;band<8;band=band+1)begin
    if(band>=first_band && band<apex)earlier_rim=smallest(earlier_rim,profile[4*band+:4]);
    if(band>apex && band<=last_band)later_rim=smallest(later_rim,profile[4*band+:4]);
   end
   rim=largest(earlier_rim,later_rim);
   center=profile[4*apex+:4];
   opening_depth=center>rim ? center-rim:4'd0;
  end
 endfunction

 // The horizontal stroke must form a rim of that opening: it must be
 // on the appropriate side of the apex and protrude from it.
 function bar_reaches(input [31:0] profile,input [7:0] bars,
                      input integer first_band,last_band,apex);
  integer band;
  begin
   bar_reaches=0;
   for(band=0;band<8;band=band+1)
    if(band>=first_band && band<=last_band && bars[band] &&
       profile[4*band+:4]<profile[4*apex+:4])bar_reaches=1;
  end
 endfunction

 reg [3:0] upper_left_depth[1:3],upper_right_depth[1:3];
 reg [3:1] upper_bar_lip;
 reg [6:3] lower_bar_lip;
 reg [3:0] lower_left_depth[4:6],lower_right_depth[3:6];
 // Permit the turning point to move by a row or two with slant or sampling.
 for(genvar band=1;band<=3;band=band+1)begin: upper_opening
  always @(posedge clk)if(state==DESCRIBE)begin
   upper_left_depth[band]<=opening_depth(left_profile,0,band,5);
   upper_right_depth[band]<=opening_depth(right_profile,0,band,5);
   upper_bar_lip[band]<=bar_reaches(right_profile,horizontal_bar,0,band==1 ? 0:1,band);
  end
 end
 for(genvar band=3;band<=6;band=band+1)begin: lower_opening
  always @(posedge clk)if(state==DESCRIBE)begin
   lower_right_depth[band]<=opening_depth(right_profile,1,band,7);
   lower_bar_lip[band]<=bar_reaches(right_profile,horizontal_bar,band<5 ? 5:band+1,7,band);
  end
  if(band>=4)begin: left_side
   always @(posedge clk)if(state==DESCRIBE)
    lower_left_depth[band]<=opening_depth(left_profile,3,band,7);
  end
 end

 wire [3:0] upper_left=largest(upper_left_depth[1],largest(upper_left_depth[2],upper_left_depth[3]));
 wire [3:0] upper_right=largest(upper_right_depth[1],largest(upper_right_depth[2],upper_right_depth[3]));
 wire [3:0] lower_left_opening=largest(lower_left_depth[4],largest(lower_left_depth[5],lower_left_depth[6]));
 wire [3:0] lower_right_opening=largest(largest(lower_right_depth[3],lower_right_depth[4]),
                                       largest(lower_right_depth[5],lower_right_depth[6]));
 wire upper_opening_with_bar=(upper_bar_lip[1] && upper_right_depth[1]!=0) ||
                              (upper_bar_lip[2] && upper_right_depth[2]!=0) ||
                              (upper_bar_lip[3] && upper_right_depth[3]!=0);
 wire lower_opening_with_bar=(lower_bar_lip[3] && lower_right_depth[3]!=0) ||
                              (lower_bar_lip[4] && lower_right_depth[4]!=0) ||
                              (lower_bar_lip[5] && lower_right_depth[5]!=0) ||
                              (lower_bar_lip[6] && lower_right_depth[6]!=0);
 wire openings_visible=contour_valid && row_count[0]!=0;
 wire lower_arc_left=lower_left_opening>=2 && lower_left_opening>lower_right_opening;
 reg openings_two,openings_three,openings_five;
 always @(posedge clk)if(state==DECIDE)begin
  // 2: upper left arc and lower right opening above a horizontal stroke.
  openings_two<=openings_visible && upper_left>=1 && upper_left>=upper_right &&
                lower_right_opening>lower_left_opening && lower_left_opening<2 &&
                lower_opening_with_bar;
  // 3: both openings turn left, with a waist between them.
  openings_three<=openings_visible && upper_left>=2 && upper_left>upper_right && lower_arc_left;
  // 5: upper right opening below a horizontal stroke, then a lower left arc.
  openings_five<=openings_visible && upper_right>upper_left &&
                 upper_opening_with_bar && lower_arc_left;
 end

 reg [3:0] provisional_digit;
 reg [7:0] provisional_confidence;
 reg [3:0] guess;
 reg [7:0] confidence;
 always @(*)begin
  guess=3;confidence=90;
  // Sparse grids retain the thin-stroke geometry rules.
  if(sparse_mode)begin
   if(top>=6 && row_count[7]<=3 && middle_count<=7 && !has_hole)
    begin guess=7;confidence=190;end
   else if(quarter_width && !has_hole)begin guess=1;confidence=210;end
   else if(sparse_top_loop && sparse_bottom_loop)begin
    if(through_middle)begin guess=0;confidence=230;end
    else begin guess=8;confidence=220;end
   end else if(row_count[7]<=3 && row_count[6]<=3 &&
              largest(row_count[3],late_bar)>=6 && row_count[0]<=5)
    begin guess=4;confidence=185;end
   else if(sparse_bottom_loop)begin guess=6;confidence=210;end
   else if(row_count[0]>=6 && row_count[7]<=3 && middle_count<=7 && !sparse_upper_left)
    begin guess=7;confidence=190;end
   else if(sparse_top_loop)begin
    if(row_count[0]<=4 && middle_count>=10 && row_count[7]<=4 && sparse_upper_left)
     begin guess=4;confidence=165;end
    else begin guess=9;confidence=195;end
   end else if(row_count[0]>=6 && row_count[7]<=3 && middle_count<=7)
    begin guess=7;confidence=190;end
   else if(row_count[7]>=7 && middle_count<=8)begin guess=2;confidence=190;end
   else if(middle_count>=10 && row_count[7]<=4)begin guess=4;confidence=135;end
   else if(row_count[1]>=5 && row_count[2]>=5 && sparse_upper_left)
    begin guess=5;confidence=160;end
   else if(middle_count>=8 || (sparse_upper_right && row_count[7]>=4))
    begin guess=3;confidence=140;end
   else if(row_count[7]>row_count[0])guess=2;
   else if(row_count[7]<=3)guess=7;
  end else if(rounded_head)begin guess=9;confidence=205;end
  else if(cross_with_stem)begin guess=4;confidence=195;end
  else if(top_loop && bottom_loop)begin
   if(through_middle)begin guess=0;confidence=230;end
   else begin guess=8;confidence=222;end
  end else if(straight_stem)begin guess=1;confidence=210;end
  else if(top_loop)begin
   if(loop_with_tail)begin guess=9;confidence=205;end
   else if(two_lobes)begin guess=8;confidence=158;end
   else begin guess=9;confidence=162;end
  end else if(bottom_loop)begin
   if(bowed_right)begin guess=3;confidence=147;end
   else if(lower>=upper+6'd3)begin guess=6;confidence=205;end
   else begin guess=8;confidence=158;end
  end else if(head_and_tail)begin guess=9;confidence=165;end
  else if(round_base)begin guess=6;confidence=160;end
  else if(flat_top)begin guess=7;confidence=195;end
  else if(small_stem)begin guess=1;confidence=151;end
  else if(hooked_top)begin guess=5;confidence=184;end
  else if(flat_base)begin guess=2;confidence=183;end
  else if(light_base)begin guess=6;confidence=129;end
  else if(thin_top)begin guess=7;confidence=132;end
  else if(low_crossbar)begin guess=4;confidence=134;end
  else if(wide_bottom)begin guess=2;confidence=120;end
  else if(lower_bow)confidence=170;
 end

 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
   state<=IDLE;ink<=0;open_area<=0;rounds<=0;sparse_mode<=0;
   done<=0;accepted<=0;digit<=0;margin<=0;provisional_digit<=0;provisional_confidence<=0;
  end
  else begin
   done<=0;
   case(state)
    IDLE:begin
     if(load)begin
      ink[feature_index]<=feature_value[0];sparse_mode<=feature_value[1];
     end
     if(start)begin
      // Last cell and start may arrive together.
      open_area<=PERIMETER;rounds<=0;state<=OUTSIDE;
     end
    end
    OUTSIDE:begin
     if(rounds==0)open_area<=PERIMETER & ~ink;else open_area<=expanded;
     rounds<=rounds+1'b1;
     if(rounds!=0 && (expanded==open_area || rounds==63))state<=MEASURE;
    end
    MEASURE:state<=DESCRIBE;
    DESCRIBE:state<=DECIDE;
    DECIDE:begin
     provisional_digit<=guess;
     provisional_confidence<=confidence;
     state<=RESOLVE;
    end
    RESOLVE:begin
     accepted<=|ink;
     digit<=provisional_digit;
     margin<={16'd0,provisional_confidence};
     // The broad classifier still decides the other seven digits.
     if(provisional_digit==2 || provisional_digit==3 || provisional_digit==5)begin
      if(openings_two)begin digit<=2;margin<=24'd183;end
      else if(openings_three)begin digit<=3;margin<=24'd170;end
      else if(openings_five)begin digit<=5;margin<=24'd184;end
      else if(contour_five)begin digit<=5;margin<=24'd184;end
      else if(contour_two)begin digit<=2;margin<=24'd183;end
      else if(contour_three)begin digit<=3;margin<=24'd170;end
     end
     done<=1;state<=IDLE;
    end
    default:state<=IDLE;
   endcase
  end
 end
endmodule
`endif
