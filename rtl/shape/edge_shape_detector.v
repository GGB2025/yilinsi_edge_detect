`ifndef EDGE_SHAPE_DETECTOR_V
`define EDGE_SHAPE_DETECTOR_V
// Snapshot coarse Canny occupancy, then analyse 8-connected contour components.
// One 4096x2 synchronous RAM: 0=background,1=unvisited,2=current component.
// No full-resolution frame buffer and no changes to the displayed Canny stream.
module edge_shape_detector #(
 parameter WIDTH=1920,HEIGHT=1080,BLOCK=24,GRID_W=80,GRID_H=45,FOREGROUND_MODE=0,
 parameter EXTERNAL_STACK=0,STACK_DEPTH=128,MAX_COMPONENTS=256,WATCHDOG_CYCLES=140000000
)(input wire stack_grant,input wire [15:0] stack_q,
 output wire [6:0] stack_ra,stack_wa,output wire stack_we,output wire [15:0] stack_data,
 input wire clk,rst_n,start,frame_start,canny_active,edge_valid,edge_bit,
 input wire [15:0] edge_x,edge_y,
 output wire busy,output reg done,output reg [2:0] status,
 output reg [11:0] circle_radius_px,rectangle_length_px,rectangle_width_px,
 output reg [27:0] circle_box_grid,rectangle_box_grid);
 localparam A=12;
 localparam IDLE=0,INIT=1,ARM=2,CAP=3,SCAN_R=4,SCAN_Q=5,SEED=6,
 POP=7,ACC=8,NR=9,NQ=10,NW=11,NN=12,FB=13,
 F0R=14,F0Q=15,F1R=16,F1Q=17,F2R=18,F2Q=19,F3R=20,F3Q=21,
 FE=22,CLASSIFY=23,CR=24,CQ=25,CW=26,ADV_CLEAR=27,NEXT_SCAN=28,FINISH=29,FAIL=30,
 RECT_AREA=32,RECT_SAVE=33,
 B0R=35,B0Q=36,BNR=37,BNQ=38,BWR=39,BADV=40,BCR=41,BCQ=42,BCW=43,BCADV=44,STACK_Q=45,
 FIT_TEST=50,CIRCLE_CHECK=51,
 RECT_SETUP=52,RECT_READ=53,RECT_POINT=54,RECT_ACCUM=55,
 RECT_DIV_INIT=56,RECT_DIV=57,RECT_MEAN=58,RECT_LENGTH=59,
 ORIENT_INIT=60,ORIENT_READ=61,ORIENT_POINT=62,ORIENT_STEP=63,ORIENT_MARGIN=64,ORIENT_EVAL=65;
 reg [6:0] state;
 assign busy=state!=IDLE;
 reg [1:0] bitmap[0:4095];reg [1:0] rd;
 reg mem_read,mem_write;reg [11:0] address;reg [1:0] write_data;
 always @(posedge clk)begin
  if(mem_read)rd<=bitmap[address];
  if(mem_write)bitmap[address]<=write_data;
 end
 reg [11:0] init_addr;
 reg [6:0] scan_x,scan_y,cx,cy,min_x,max_x,min_y,max_y;
 reg signed [8:0] nx,ny;
 reg [8:0] sp;
 wire [12:0] stack_value;
 assign stack_ra=sp-1'b1;
 assign stack_wa=state==SEED ? 7'd0:sp[6:0];
 assign stack_we=state==SEED || (state==NQ && rd==1 && sp<STACK_DEPTH);
 assign stack_data=state==SEED ? {3'd0,scan_y[5:0],scan_x}:{3'd0,ny[5:0],nx[6:0]};
 generate if(EXTERNAL_STACK)begin assign stack_value=stack_q[12:0];end
 else begin: local_stack
  reg [12:0] words[0:STACK_DEPTH-1];reg [12:0] q;
  always @(posedge clk)begin q<=words[stack_ra];if(stack_we)words[stack_wa]<=stack_data[12:0];end
  assign stack_value=q;
 end endgenerate
 reg [3:0] ni;
 always @(*)begin
  nx=$signed({2'b0,cx});ny=$signed({2'b0,cy});
  case(ni)
   0:nx=nx-1;1:nx=nx+1;2:ny=ny-1;3:ny=ny+1;
   4:begin nx=nx-1;ny=ny-1;end 5:begin nx=nx+1;ny=ny-1;end
   6:begin nx=nx-1;ny=ny+1;end 7:begin nx=nx+1;ny=ny+1;end
   default:;
  endcase
 end
 wire neighbor_ok=nx>=0 && nx<GRID_W && ny>=0 && ny<GRID_H;
 reg signed [8:0] fx,fy;
 reg signed [8:0] rx,ry;
 wire feature_ok=rx>=0 && rx<GRID_W && ry>=0 && ry<GRID_H;
 // Foreground mode first derives a boundary using the existing two-bit RAM.
 // Bit0 retains the original mask until all bit1 boundary decisions are saved.
 reg b_center,b_all;reg [1:0] bn;reg signed [8:0] bx,by;
 always @(*)begin
  bx=$signed({2'b0,scan_x});by=$signed({2'b0,scan_y});
  case(bn)0:bx=bx-1;1:bx=bx+1;2:by=by-1;default:by=by+1;endcase
 end
 wire b_ok=bx>=0 && bx<GRID_W && by>=0 && by<GRID_H;
 reg cap_valid,cap_bit;reg [6:0] cap_x,cap_y;
 always @(posedge clk)begin
  cap_valid<=edge_valid && canny_active && edge_x<WIDTH && edge_y<HEIGHT;
  cap_bit<=edge_bit;cap_x<=edge_x[10:0]/BLOCK;cap_y<=edge_y[10:0]/BLOCK;
 end
 always @(*)begin
  rx=fx;ry=fy;
  if(state==F1R || state==F1Q || state==F3R || state==F3Q)rx=fx+1;
  if(state==F2R || state==F2Q || state==F3R || state==F3Q)ry=fy+1;
  mem_read=0;mem_write=0;address=0;write_data=0;
  case(state)
   INIT:begin mem_write=1;address=init_addr;end
   B0R,BCR:begin mem_read=1;address=scan_y*GRID_W+scan_x;end
   BNR:begin mem_read=b_ok;address=by*GRID_W+bx;end
   BWR:begin mem_write=1;address=scan_y*GRID_W+scan_x;write_data={b_center && !b_all,b_center};end
   BCW:begin mem_write=1;address=scan_y*GRID_W+scan_x;write_data={1'b0,b_center};end
   CAP:begin mem_write=cap_valid && cap_bit && cap_x<GRID_W && cap_y<GRID_H;address=cap_y*GRID_W+cap_x;write_data=1;end
   SCAN_R:begin mem_read=1;address=scan_y*GRID_W+scan_x;end
   SEED:begin mem_write=1;address=scan_y*GRID_W+scan_x;write_data=2;end
   NR:begin mem_read=neighbor_ok;address=ny*GRID_W+nx;end
   NW:begin mem_write=1;address=ny*GRID_W+nx;write_data=2;end
   F0R,F1R,F2R,F3R:begin mem_read=feature_ok;address=ry*GRID_W+rx;end
   CR,RECT_READ,ORIENT_READ:begin mem_read=1;address=fy*GRID_W+fx;end
   CW:begin mem_write=1;address=fy*GRID_W+fx;end
   default:;
  endcase
 end
 function signed [12:0] proj_u(input integer k,input [6:0] x,y);
 reg signed [12:0] xx,yy;
 begin xx=$signed({1'b0,x});yy=$signed({1'b0,y});
  case(k)
   0:proj_u=16*xx;1:proj_u=16*xx+2*yy;2:proj_u=15*xx+4*yy;
   3:proj_u=15*xx+6*yy;4:proj_u=14*xx+8*yy;5:proj_u=13*xx+10*yy;
   6:proj_u=11*xx+11*yy;7:proj_u=10*xx+13*yy;8:proj_u=8*xx+14*yy;
   9:proj_u=6*xx+15*yy;10:proj_u=4*xx+15*yy;default:proj_u=2*xx+16*yy;
  endcase
 end endfunction
 function signed [12:0] proj_v(input integer k,input [6:0] x,y);
 reg signed [12:0] xx,yy;
 begin xx=$signed({1'b0,x});yy=$signed({1'b0,y});
  case(k)
   0:proj_v=16*yy;1:proj_v=-2*xx+16*yy;2:proj_v=-4*xx+15*yy;
   3:proj_v=-6*xx+15*yy;4:proj_v=-8*xx+14*yy;5:proj_v=-10*xx+13*yy;
   6:proj_v=-11*xx+11*yy;7:proj_v=-13*xx+10*yy;8:proj_v=-14*xx+8*yy;
   9:proj_v=-15*xx+6*yy;10:proj_v=-15*xx+4*yy;default:proj_v=-16*xx+2*yy;
  endcase
 end endfunction
 reg signed [12:0] umin,umax,vmin,vmax;
 reg [12:0] rect_score;
 reg [3:0] corners;
 reg score_pass,circle_candidate;
 reg [12:0] component_pixels,circle_inliers;reg [8:0] component_count;
 // Serialize the same twelve orientation equations. This saves duplicated
 // arithmetic and projection registers; geometry and acceptance are unchanged.
 reg [3:0] orientation_index;
 reg signed [12:0] projected_u,projected_v,lower_u,upper_u,lower_v,upper_v;
 wire ul=projected_u<=lower_u,ur=projected_u>=upper_u;
 wire vt=projected_v<=lower_v,vb=projected_v>=upper_v;
 reg [12:0] fit_du,fit_dv,fit_score;
 reg [3:0] fit_corners;
 wire orientation_fit=fit_score*10>=component_pixels*9 && fit_corners==4'b1111 &&
     fit_du>=112 && fit_dv>=112 && fit_du<=fit_dv*6 && fit_dv<=fit_du*6;

 reg [12:0] rect_current_best_score,rect_selected_du,rect_selected_dv;
 reg signed [12:0] best_low_u,best_high_u,best_low_v,best_high_v;
 reg [25:0] rect_component_area;
 reg [3:0] rect_orientation;
 reg signed [12:0] side_low_u,side_high_u,side_low_v,side_high_v;
 reg signed [24:0] side_sum[0:3];
 reg [11:0] side_count[0:3];
 reg signed [12:0] side_mean[0:3];
 reg [2:0] div_side;
 reg [25:0] div_bits;
 reg [12:0] div_den,div_rem;
 reg [4:0] div_step;
 reg div_negative;
 wire signed [24:0] div_sum=side_sum[div_side[1:0]];
 wire [24:0] div_abs=div_sum[24] ? -div_sum:div_sum;
 reg [12:0] rect_u_px,rect_v_px;
 wire [13:0] div_shift={div_rem,div_bits[25]};
 wire div_take=div_shift>={1'b0,div_den};
 wire [25:0] div_next={div_bits[24:0],div_take};
 wire [12:0] distance_u=side_mean[1]-side_mean[0];
 wire [12:0] distance_v=side_mean[3]-side_mean[2];
 wire signed [13:0] du0=$signed(projected_u)-$signed(side_low_u);
 wire signed [13:0] du1=$signed(side_high_u)-$signed(projected_u);
 wire signed [13:0] dv0=$signed(projected_v)-$signed(side_low_v);
 wire signed [13:0] dv1=$signed(side_high_v)-$signed(projected_v);
 wire [13:0] du=du0<=du1 ? du0:du1;
 wire [13:0] dv=dv0<=dv1 ? dv0:dv1;
 wire [1:0] side_id=du<=dv ? {1'b0,du0>du1}:{1'b1,dv0>dv1};
 wire signed [12:0] side_point=side_id[1] ? projected_v:projected_u;
 // Q4 magnitude of the selected projection basis, rounded to 1/16.
 function [12:0] basis_norm(input [3:0] direction);
  begin
   case(direction)
    0:basis_norm=256;
    1,11:basis_norm=258;
    2,10:basis_norm=248;
    3,9:basis_norm=258;
    4,8:basis_norm=258;
    5,7:basis_norm=262;
    default:basis_norm=249;
   endcase
  end
 endfunction
 wire [12:0] norm=basis_norm(rect_orientation);
 wire [25:0] length_numerator=(div_side==4 ? distance_u:distance_v)*(BLOCK*16)+(norm>>1);

 reg [7:0] sectors;reg point_present;
 reg signed [8:0] dx,dy;
 wire [8:0] abs_dx=dx[8] ? -dx:dx,abs_dy=dy[8] ? -dy:dy;
 wire [2:0] octant={dy[8],dx[8],abs_dx<abs_dy};
 reg [17:0] radial;reg [15:0] radius_base;
 // Use the synchronous bitmap-read cycles to pipeline the radial test.
 // Values/formula are unchanged; do not chain a DSP and two comparators
 // into the 140 MHz circle_inliers clock-enable path.
 reg [31:0] radius_inner_bound,radius_outer_bound,radial_scaled;
 wire [7:0] span_x={1'b0,max_x}-{1'b0,min_x},span_y={1'b0,max_y}-{1'b0,min_y};
 wire [15:0] circle_radius_candidate=(((span_x+span_y+2)*BLOCK)+2)>>2;
 reg [3:0] quad;
 wire [2:0] quad_count={2'b0,quad[0]}+{2'b0,quad[1]}+{2'b0,quad[2]}+{2'b0,quad[3]};
 wire signed [15:0] euler_term=quad_count==1 ? 16'sd1:quad_count==3 ? -16'sd1:quad_count==2 && quad[0]==quad[3] ? -16'sd2:16'sd0;
 reg signed [15:0] euler_sum;
 reg found_circle,found_rectangle,capture_seen;reg [25:0] rectangle_best_area;
 reg [27:0] watchdog;
 integer k;
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
   state<=IDLE;done<=0;status<=0;init_addr<=0;b_center<=0;b_all<=0;bn<=0;sp<=0;scan_x<=0;scan_y<=0;
   cx<=0;cy<=0;min_x<=0;max_x<=0;min_y<=0;max_y<=0;ni<=0;fx<=0;fy<=0;
   component_pixels<=0;component_count<=0;circle_inliers<=0;sectors<=0;point_present<=0;
   dx<=0;dy<=0;radial<=0;radius_base<=0;quad<=0;euler_sum<=0;
   radius_inner_bound<=0;radius_outer_bound<=0;radial_scaled<=0;
   found_circle<=0;found_rectangle<=0;capture_seen<=0;watchdog<=0;
   circle_radius_px<=0;rectangle_length_px<=0;rectangle_width_px<=0;rectangle_best_area<=0;
   circle_box_grid<=0;rectangle_box_grid<=0;
   rect_current_best_score<=0;rect_selected_du<=0;rect_selected_dv<=0;rect_component_area<=0;
   orientation_index<=0;score_pass<=0;circle_candidate<=0;
   projected_u<=0;projected_v<=0;lower_u<=0;upper_u<=0;lower_v<=0;upper_v<=0;
   fit_du<=0;fit_dv<=0;fit_score<=0;fit_corners<=0;
   best_low_u<=0;best_high_u<=0;best_low_v<=0;best_high_v<=0;
   umin<=0;umax<=0;vmin<=0;vmax<=0;rect_score<=0;corners<=0;
   rect_orientation<=0;side_low_u<=0;side_high_u<=0;side_low_v<=0;side_high_v<=0;
   div_side<=0;div_bits<=0;div_den<=0;div_rem<=0;div_step<=0;div_negative<=0;rect_u_px<=0;rect_v_px<=0;
   for(k=0;k<4;k=k+1)begin side_sum[k]<=0;side_count[k]<=0;side_mean[k]<=0;end
  end else begin
   done<=0;
   if(state==IDLE)watchdog<=0;else watchdog<=watchdog+1'b1;
   case(state)
    IDLE:if(start)begin
     state<=INIT;init_addr<=0;status<=1;found_circle<=0;found_rectangle<=0;component_count<=0;
     circle_radius_px<=0;rectangle_length_px<=0;rectangle_width_px<=0;rectangle_best_area<=0;
   circle_box_grid<=0;rectangle_box_grid<=0;
    end
    INIT:if(init_addr==GRID_W*GRID_H-1)state<=ARM;else init_addr<=init_addr+1'b1;
    ARM:if(frame_start && canny_active)begin state<=CAP;capture_seen<=0;end
    CAP:begin
     if(edge_valid && canny_active)capture_seen<=1;
     if(frame_start)begin
      if(capture_seen)begin scan_x<=0;scan_y<=0;state<=FOREGROUND_MODE ? B0R:SCAN_R;end
      else begin status<=7;done<=1;state<=IDLE;end
     end
    end
    B0R:state<=B0Q;
    B0Q:begin b_center<=rd[0];b_all<=1;bn<=0;state<=rd[0] ? BNR:BWR;end
    BNR:state<=BNQ;
    BNQ:begin
     if(!b_ok || !rd[0])b_all<=0;
     if(bn==3)state<=BWR;else begin bn<=bn+1'b1;state<=BNR;end
    end
    BWR:state<=BADV;
    BADV:if(scan_x==GRID_W-1 && scan_y==GRID_H-1)begin scan_x<=0;scan_y<=0;state<=BCR;end
     else begin if(scan_x==GRID_W-1)begin scan_x<=0;scan_y<=scan_y+1'b1;end else scan_x<=scan_x+1'b1;state<=B0R;end
    BCR:state<=BCQ;
    BCQ:begin b_center<=rd[1];state<=BCW;end
    BCW:state<=BCADV;
    BCADV:if(scan_x==GRID_W-1 && scan_y==GRID_H-1)begin scan_x<=0;scan_y<=0;state<=SCAN_R;end
     else begin if(scan_x==GRID_W-1)begin scan_x<=0;scan_y<=scan_y+1'b1;end else scan_x<=scan_x+1'b1;state<=BCR;end
    SCAN_R:state<=SCAN_Q;
    SCAN_Q:if(rd==1)begin
      if(component_count==MAX_COMPONENTS)state<=FAIL;
      else begin component_count<=component_count+1'b1;state<=SEED;end
     end else state<=NEXT_SCAN;
    SEED:begin
     sp<=1;component_pixels<=0;
     min_x<=scan_x;max_x<=scan_x;min_y<=scan_y;max_y<=scan_y;
       state<=POP;
    end
    POP:if(sp==0)state<=FB;else state<=STACK_Q;
    STACK_Q:begin cx<=stack_value[6:0];cy<={1'b0,stack_value[12:7]};sp<=sp-1'b1;state<=ACC;end
    ACC:begin
     component_pixels<=component_pixels+1'b1;
     if(cx<min_x)min_x<=cx;if(cx>max_x)max_x<=cx;
     if(cy<min_y)min_y<=cy;if(cy>max_y)max_y<=cy;
     ni<=0;state<=NR;
    end
    NR:state<=neighbor_ok ? NQ:NN;
    NQ:if(rd==1)begin
     if(sp==STACK_DEPTH)state<=FAIL;
     else begin
      sp<=sp+1'b1;state<=NW;
     end
    end else state<=NN;
    NW:state<=NN;
    NN:if(ni==7)state<=POP;else begin ni<=ni+1'b1;state<=NR;end
    FB:begin
     fx<=$signed({2'b0,min_x})-1;fy<=$signed({2'b0,min_y})-1;
     radius_base<=span_x*span_x+span_y*span_y;circle_inliers<=0;sectors<=0;euler_sum<=0;
     state<=F0R;
    end
    F0R:begin
     // Small contours have greater quantization error on the coarse grid.
     radius_inner_bound<=span_x<=14 && span_y<=14 ? radius_base*11:radius_base*15;
     radius_outer_bound<=span_x<=14 && span_y<=14 ? radius_base*29:radius_base*25;
     state<=F0Q;
    end
    F0Q:begin
     quad[0]<=feature_ok && rd==2;point_present<=feature_ok && rd==2;
     dx<=$signed({1'b0,fx[6:0],1'b0})-$signed({2'b0,min_x})-$signed({2'b0,max_x});
     dy<=$signed({1'b0,fy[6:0],1'b0})-$signed({2'b0,min_y})-$signed({2'b0,max_y});
     state<=F1R;
    end
    F1R:state<=F1Q;
    F1Q:begin
     quad[1]<=feature_ok && rd==2;radial<=dx*dx+dy*dy;
     state<=F2R;
    end
    F2R:begin radial_scaled<=radial*40;state<=F2Q;end
    F2Q:begin
     quad[2]<=feature_ok && rd==2;
     if(point_present)begin
      if(radial_scaled>=radius_inner_bound && radial_scaled<=radius_outer_bound)circle_inliers<=circle_inliers+1'b1;
      sectors[octant]<=1'b1;
     end
     state<=F3R;
    end
    F3R:state<=F3Q;
    F3Q:begin quad[3]<=feature_ok && rd==2;state<=FE;end
    FE:begin
     // Euler numerator for 8-connected foreground / 4-connected background.
     euler_sum<=euler_sum+euler_term;
     if(fx==$signed({2'b0,max_x}) && fy==$signed({2'b0,max_y}))state<=CLASSIFY;
     else begin
      if(fx==$signed({2'b0,max_x}))begin fx<=$signed({2'b0,min_x})-1;fy<=fy+1'b1;end
      else fx<=fx+1'b1;
      state<=F0R;
     end
    end
    CLASSIFY:begin
     circle_candidate<=span_x*5>=span_y*4 && span_x*4<=span_y*5 &&
                       circle_inliers*10>=component_pixels*9 && sectors==8'hff;
     fx<=$signed({2'b0,min_x});fy<=$signed({2'b0,min_y});state<=CR;
     if(component_pixels>=24 && span_x>=7 && span_y>=7 && min_x>=1 && min_y>=1 && max_x<GRID_W-1 && max_y<GRID_H-1 && euler_sum==0)begin
      // Check for four supported straight sides before applying the circle test.
      orientation_index<=0;rect_current_best_score<=0;state<=ORIENT_INIT;
     end
    end
    // Reuse one set of accumulators and scan the saved contour twice per angle.
    ORIENT_INIT:begin
     umin<=13'sd4095;umax<=-13'sd4095;vmin<=13'sd4095;vmax<=-13'sd4095;
     score_pass<=0;rect_score<=0;corners<=0;
     fx<=$signed({2'b0,min_x});fy<=$signed({2'b0,min_y});state<=ORIENT_READ;
    end
    ORIENT_READ:state<=ORIENT_POINT;
    ORIENT_POINT:begin
     projected_u<=proj_u(orientation_index,fx[6:0],fy[6:0]);
     projected_v<=proj_v(orientation_index,fx[6:0],fy[6:0]);
     point_present<=rd==2;state<=ORIENT_STEP;
    end
    ORIENT_STEP:begin
     if(point_present)begin
      if(score_pass)begin
       if(ul || ur || vt || vb)rect_score<=rect_score+1'b1;
       corners<=corners|{(ur && vb),(ul && vb),(ur && vt),(ul && vt)};
      end else begin
       if(projected_u<umin)umin<=projected_u;
       if(projected_u>umax)umax<=projected_u;
       if(projected_v<vmin)vmin<=projected_v;
       if(projected_v>vmax)vmax<=projected_v;
      end
     end
     if(fx==$signed({2'b0,max_x}) && fy==$signed({2'b0,max_y}))begin
      state<=score_pass ? ORIENT_EVAL:ORIENT_MARGIN;
     end else begin
      if(fx==$signed({2'b0,max_x}))begin fx<=$signed({2'b0,min_x});fy<=fy+1'b1;end
      else fx<=fx+1'b1;
      state<=ORIENT_READ;
     end
    end
    ORIENT_MARGIN:begin
     fit_du<=umax-umin;fit_dv<=vmax-vmin;
     // When the outline is also round, require all four corners to lie
     // close to the projected extremes. This rejects small rasterized disks.
     lower_u<=umin+(circle_candidate ? 13'sd12:13'sd22)+((umax-umin)>>>5);
     upper_u<=umax-(circle_candidate ? 13'sd12:13'sd22)-((umax-umin)>>>5);
     lower_v<=vmin+(circle_candidate ? 13'sd12:13'sd22)+((vmax-vmin)>>>5);
     upper_v<=vmax-(circle_candidate ? 13'sd12:13'sd22)-((vmax-vmin)>>>5);
     score_pass<=1;fx<=$signed({2'b0,min_x});fy<=$signed({2'b0,min_y});state<=ORIENT_READ;
    end
    ORIENT_EVAL:begin fit_score<=rect_score;fit_corners<=corners;state<=FIT_TEST;end
    FIT_TEST:begin
     if(orientation_fit && fit_score>rect_current_best_score)begin
      rect_current_best_score<=fit_score;rect_selected_du<=fit_du;rect_selected_dv<=fit_dv;
      best_low_u<=umin;best_high_u<=umax;best_low_v<=vmin;best_high_v<=vmax;
      rect_orientation<=orientation_index;
     end
     if(orientation_index<11)begin orientation_index<=orientation_index+1'b1;state<=ORIENT_INIT;end
     else if(rect_current_best_score!=0 || orientation_fit)state<=RECT_AREA;
     else state<=CIRCLE_CHECK;
    end
    CIRCLE_CHECK:begin
     if(circle_candidate)begin
      found_circle<=1;
      if(circle_radius_candidate>circle_radius_px)begin
       circle_radius_px<=circle_radius_candidate[11:0];circle_box_grid<={min_x,min_y,max_x,max_y};
      end
     end
     fx<=$signed({2'b0,min_x});fy<=$signed({2'b0,min_y});state<=CR;
    end
    // Fit four offsets by least squares with common orthogonal axes.
    // Each contour sample votes for its nearest side. For fixed axes, the
    // least-squares normal offset is the mean of the side's projections.
    RECT_AREA:begin
     rect_component_area<=rect_selected_du*rect_selected_dv;
     side_low_u<=best_low_u;side_high_u<=best_high_u;
     side_low_v<=best_low_v;side_high_v<=best_high_v;
     orientation_index<=rect_orientation;state<=RECT_SETUP;
    end
    RECT_SETUP:begin
     for(k=0;k<4;k=k+1)begin side_sum[k]<=0;side_count[k]<=0;end
     fx<=$signed({2'b0,min_x});fy<=$signed({2'b0,min_y});state<=RECT_READ;
    end
    RECT_READ:state<=RECT_POINT;
    RECT_POINT:begin
     projected_u<=proj_u(orientation_index,fx[6:0],fy[6:0]);
     projected_v<=proj_v(orientation_index,fx[6:0],fy[6:0]);
     point_present<=rd==2;state<=RECT_ACCUM;
    end
    RECT_ACCUM:begin
     if(point_present)begin
      side_sum[side_id]<=side_sum[side_id]+side_point;
      side_count[side_id]<=side_count[side_id]+1'b1;
     end
     if(fx==$signed({2'b0,max_x}) && fy==$signed({2'b0,max_y}))begin div_side<=0;state<=RECT_DIV_INIT;end
     else begin
      if(fx==$signed({2'b0,max_x}))begin fx<=$signed({2'b0,min_x});fy<=fy+1'b1;end
      else fx<=fx+1'b1;
      state<=RECT_READ;
     end
    end
    RECT_DIV_INIT:begin
     div_step<=0;div_rem<=0;
     if(div_side>=4)begin div_bits<=length_numerator;div_den<=norm;div_negative<=0;state<=RECT_DIV;end
     else if(side_count[div_side[1:0]]<3)state<=CIRCLE_CHECK;
     else begin
      div_den<={1'b0,side_count[div_side[1:0]]};div_negative<=div_sum[24];
      div_bits<={1'b0,div_abs}+
       (side_count[div_side[1:0]]>>1);
      state<=RECT_DIV;
     end
    end
    RECT_DIV:begin
     div_bits<=div_next;div_rem<=div_take ? div_shift-{1'b0,div_den}:div_shift;
     if(div_step==25)state<=div_side<4 ? RECT_MEAN:RECT_LENGTH;
     else div_step<=div_step+1'b1;
    end
    RECT_MEAN:begin
     side_mean[div_side[1:0]]<=div_negative ? -div_bits[12:0]:div_bits[12:0];
     div_side<=div_side+1'b1;state<=RECT_DIV_INIT;
    end
    RECT_LENGTH:begin
     // In fitted (u,v) space adjacent corners share one coordinate.
     // Their Euclidean separation is delta / |basis|, scaled to pixels.
     // Add one cell to convert the outer occupied cell centers to extents.
     if(div_side==4)begin rect_u_px<=div_bits[12:0]+BLOCK;div_side<=5;state<=RECT_DIV_INIT;end
     else begin rect_v_px<=div_bits[12:0]+BLOCK;state<=RECT_SAVE;end
    end
    RECT_SAVE:begin
     if(rect_component_area>rectangle_best_area && rect_u_px>BLOCK && rect_v_px>BLOCK)begin
      found_rectangle<=1;
      rectangle_best_area<=rect_component_area;
      rectangle_box_grid<={min_x,min_y,max_x,max_y};
      rectangle_length_px<=rect_u_px>=rect_v_px ? rect_u_px[11:0]:rect_v_px[11:0];
      rectangle_width_px<=rect_u_px>=rect_v_px ? rect_v_px[11:0]:rect_u_px[11:0];
     end
     fx<=$signed({2'b0,min_x});fy<=$signed({2'b0,min_y});state<=CR;
    end
    CR:state<=CQ;
    CQ:state<=rd==2 ? CW:ADV_CLEAR;
    CW:state<=ADV_CLEAR;
    ADV_CLEAR:if(fx==$signed({2'b0,max_x}) && fy==$signed({2'b0,max_y}))state<=NEXT_SCAN;
     else begin
      if(fx==$signed({2'b0,max_x}))begin fx<=$signed({2'b0,min_x});fy<=fy+1'b1;end else fx<=fx+1'b1;
      state<=CR;
     end
    NEXT_SCAN:if(scan_x==GRID_W-1 && scan_y==GRID_H-1)state<=FINISH;
     else begin
      if(scan_x==GRID_W-1)begin scan_x<=0;scan_y<=scan_y+1'b1;end else scan_x<=scan_x+1'b1;
      state<=SCAN_R;
     end
    FINISH:begin status<=found_circle ? (found_rectangle ? 3'd5:3'd3):(found_rectangle ? 3'd4:3'd2);done<=1;state<=IDLE;end
    FAIL:begin status<=6;done<=1;state<=IDLE;end
    default:state<=IDLE;
   endcase
   if(state!=IDLE && watchdog==WATCHDOG_CYCLES-1)begin status<=7;done<=1;state<=IDLE;end
   if(EXTERNAL_STACK && !stack_grant && state!=IDLE)begin state<=IDLE;done<=1;status<=7;end
  end
 end
endmodule
`endif
