`ifndef DIGIT_REGIONS_V
`define DIGIT_REGIONS_V
// Run-length 8-connected labeling. Match only to actual runs in y-1.
// The two rows share the geometry scratchpad (32 runs x 2 words x 2 rows).
module digit_regions #(parameter WIDTH=1920,HEIGHT=1080,MAX_DIGITS=10)(
 input wire clk,rst_n,start,frame_start,in_valid,ink,input wire [10:0] x,y,
 input wire full_frame,input wire [15:0] store_q,
 output wire [6:0] store_ra,store_wa,output wire store_we,output wire [15:0] store_data,
 output reg done,overflow,output reg [3:0] count,output wire [MAX_DIGITS*44-1:0] boxes);
 localparam IDLE=0,ARM=1,NEXT=2,READ_L=3,READ_R=4,COMPARE=5,MERGE=6,
            WRITE_L=7,WRITE_R=8,COLLECT=9,SORT_LOAD=10,SORT_PAIR=11,FINISH=12,ALLOC=13,FIND_SLOT=14,SORT_WRITE=15,
            JOIN_LOAD=16,JOIN_TEST=17,JOIN_STORE=18,COLLECT_TEST=19,COLLECT_STORE=20;
 reg [4:0] state;
 reg scanning,finished,run_active;
 reg [10:0] first_x,last_x,run_y;
 wire sample=scanning && !frame_start && in_valid && ink;
 // Allow one missing ink sample inside a stroke on valid raster clocks.
 wire close_run=scanning && run_active &&
                (frame_start || !in_valid || y!=run_y || x>{1'b0,last_x}+12'd2);
 wire useful_run=close_run;
 reg [32:0] queue[0:7];
 reg [2:0] wp,rp;
 reg [3:0] queued;
 wire pop=state==NEXT && queued!=0;
 wire push=useful_run && (queued<8 || pop);
 reg [10:0] a,b,row_y,previous_y;
 reg have_row,bank,use_previous;
 reg [5:0] written,previous_count,scan_pos,left_cursor;
 reg [10:0] old_left;
 reg [3:0] old_label,root;
 wire [43:0] bounds[0:15];
 reg [3:0] alias_of[0:15];
 reg [10:0] label_row[0:15];
 reg [15:0] used;
 reg [15:0] allocated;
 reg [3:0] free_index;
 reg have_root,discard_run;
 reg [3:0] collect_index,sort_index,pass_index;
 reg [43:0] box_a,box_b;
 reg swap_pending;

 // Nonblocking read of run left / label then run right. Both words use
 // the bank opposite the current row.
 assign store_ra={~bank,scan_pos[4:0],state==READ_R};
 assign store_wa={bank,written[4:0],state==WRITE_R};
 assign store_we=(state==WRITE_L || state==WRITE_R) && written<32 && !discard_run;
 assign store_data=state==WRITE_L ? {1'b0,root,a}:{5'd0,b};
 wire [3:0] other_root=alias_of[old_label];
 wire joining=state==JOIN_LOAD || state==JOIN_STORE;
 wire [3:0] read_a=(joining || state==COLLECT) ? collect_index:state==FIND_SLOT ? free_index:root;
 wire [43:0] current_bounds=bounds[read_a],other_bounds=bounds[joining ? sort_index:other_root];
 wire [10:0] cx0=current_bounds[10:0],cx1=current_bounds[21:11];
 wire [10:0] cy0=current_bounds[32:22],cy1=current_bounds[43:33];
 wire [10:0] ox0=other_bounds[10:0],ox1=other_bounds[21:11],oy0=other_bounds[32:22],oy1=other_bounds[43:33];
 wire join_fragments=state==JOIN_STORE && swap_pending;
 wire [11:0] box_w={1'b0,cx1}-{1'b0,cx0}+1'b1;
 wire [11:0] box_h={1'b0,cy1}-{1'b0,cy0}+1'b1;
 wire [11:0] min_height=full_frame ? (HEIGHT/40>8 ? HEIGHT/40:8):(HEIGHT/80>8 ? HEIGHT/80:8);
 wire free_now=!allocated[free_index] ||
   (!used[free_index] && {1'b0,label_row[free_index]}+12'd1<row_y) ||
   (used[free_index] && {1'b0,cy1}+12'd1<row_y && box_h<min_height && box_w<min_height);
 wire new_label=state==FIND_SLOT && free_now;
 wire merge_label=state==MERGE && have_root && other_root!=root;
 wire update_label=state==ALLOC && have_root;
 wire [3:0] write_slot=joining ? collect_index:new_label ? free_index:root;
 wire [43:0] write_bounds=new_label ? {row_y,row_y,b,a} :
   (merge_label || joining) ? {(joining && oy1>cy1 ? oy1:cy1),(oy0<cy0 ? oy0:cy0),(ox1>cx1 ? ox1:cx1),(ox0<cx0 ? ox0:cx0)} :
                 {row_y,cy0,(b>cx1 ? b:cx1),(a<cx0 ? a:cx0)};
 // Register the candidate box before geometry tests. Register acceptance
 // again before driving the result-bank write enables.
 wire [11:0] candidate_w={1'b0,box_a[21:11]}-{1'b0,box_a[10:0]}+1'b1;
 wire [11:0] candidate_h={1'b0,box_a[43:33]}-{1'b0,box_a[32:22]}+1'b1;
 wire plausible=used[collect_index] && candidate_w>=2 &&
   {candidate_w,6'b0}>={6'd0,candidate_h} && candidate_h>=min_height &&
   candidate_h<=(full_frame ? HEIGHT*3/4:HEIGHT*3/8) && candidate_w<=(candidate_h<<1) &&
   (full_frame ? box_a[32:22]>24 && box_a[43:33]<HEIGHT-25 && box_a[10:0]>24 && box_a[21:11]<WIDTH-25:
                 box_a[32:22]>0 && box_a[43:33]<HEIGHT/2-1 && box_a[10:0]>0 && box_a[21:11]<WIDTH/2-1);
 wire [11:0] overlap_top=box_a[32:22]>box_b[32:22] ? box_a[32:22]:box_b[32:22];
 wire [11:0] overlap_bottom=box_a[43:33]<box_b[43:33] ? box_a[43:33]:box_b[43:33];
 wire [11:0] height_a={1'b0,box_a[43:33]}-{1'b0,box_a[32:22]}+1'b1;
 wire [11:0] height_b={1'b0,box_b[43:33]}-{1'b0,box_b[32:22]}+1'b1;
 // Capture both rectangles before comparing them, then register the
 // decision before it drives the write enables of the rectangle bank.
 wire [10:0] ax0=box_a[10:0],ax1=box_a[21:11],ay0=box_a[32:22],ay1=box_a[43:33];
 wire [10:0] bx0=box_b[10:0],bx1=box_b[21:11],by0=box_b[32:22],by1=box_b[43:33];
 wire [11:0] left_max=ax0>=bx0 ? ax0:bx0;
 wire [11:0] right_min=ax1<bx1 ? ax1:bx1;
 wire [11:0] max_piece_height=full_frame ? 12'd55:12'd28;
 wire short_piece=height_a<=max_piece_height || height_b<=max_piece_height;
 wire join_horizontal=right_min+(full_frame ? 12'd9:12'd5)>=left_max;
 wire join_vertical=overlap_bottom+(full_frame ? 12'd18:12'd9)>=overlap_top &&
                    overlap_bottom<=overlap_top+12'd3;
 wire contains_piece=(ax0<=bx0 && ax1>=bx1 && ay0<=by0 && ay1>=by1) ||
                     (bx0<=ax0 && bx1>=ax1 && by0<=ay0 && by1>=ay1);
 // Only join vertically stacked fragments or one short fragment inside a larger one.
 wire join_candidate=used[collect_index] && used[sort_index] &&
                     ((join_horizontal && join_vertical) || (short_piece && contains_piece));
 wire same_line=overlap_bottom>=overlap_top &&
    ((overlap_bottom-overlap_top+12'd1)<<1)>=(height_a<height_b ? height_a:height_b);
 wire swap=same_line ? box_a[10:0]>box_b[10:0]:box_a[32:22]>box_b[32:22];

 integer i;
 genvar k;
 generate
  for(k=0;k<16;k=k+1)begin: bounds_bank
   reg [43:0] value;
   always @(posedge clk)if((new_label || merge_label || update_label || join_fragments) && write_slot==k)value<=write_bounds;
   assign bounds[k]=value;
  end
  for(k=0;k<MAX_DIGITS;k=k+1)begin: result_bank
   reg [43:0] value;
   wire collect=state==COLLECT_STORE && swap_pending && count<MAX_DIGITS;
   wire write_a=state==SORT_PAIR && swap;
   wire write_b=state==SORT_WRITE && swap_pending;
   wire [3:0] slot=collect ? count:write_a ? sort_index:sort_index+1'b1;
   wire [43:0] payload=write_a ? box_b:box_a;
   always @(posedge clk)if((collect || write_a || write_b) && slot==k)value<=payload;
   assign boxes[k*44+:44]=value;
  end
 endgenerate
 always @(posedge clk)if(push)queue[wp]<={run_y,last_x,first_x};
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
   state<=IDLE;scanning<=0;finished<=0;run_active<=0;first_x<=0;last_x<=0;run_y<=0;
   wp<=0;rp<=0;queued<=0;done<=0;overflow<=0;count<=0;
   a<=0;b<=0;row_y<=0;previous_y<=0;have_row<=0;bank<=0;use_previous<=0;
   written<=0;previous_count<=0;scan_pos<=0;left_cursor<=0;old_left<=0;old_label<=0;
   root<=0;allocated<=0;free_index<=0;used<=0;have_root<=0;discard_run<=0;
   collect_index<=0;sort_index<=0;pass_index<=0;box_a<=0;box_b<=0;swap_pending<=0;
  end else begin
   done<=0;
   if(push)wp<=wp+1'b1;
   if(pop)rp<=rp+1'b1;
   case({push,pop})
    2'b10:queued<=queued+1'b1;
    2'b01:queued<=queued-1'b1;
    default:;
   endcase
   if(scanning)begin
    if(close_run)begin run_active<=0;if(useful_run && !push)overflow<=1;end
    if(sample)begin
     if(!run_active || close_run)begin first_x<=x;run_y<=y;end
     last_x<=x;run_active<=1;
    end
    if(frame_start)begin scanning<=0;finished<=1;end
   end
   case(state)
    IDLE:if(start)state<=ARM;
    ARM:if(frame_start)begin
     scanning<=1;finished<=0;run_active<=0;queued<=0;wp<=0;rp<=0;
     overflow<=0;count<=0;used<=0;allocated<=0;
     have_row<=0;written<=0;previous_count<=0;left_cursor<=0;state<=NEXT;
    end
    NEXT:if(pop)begin
     {row_y,b,a}<=queue[rp];have_root<=0;discard_run<=0;
     if(!have_row || queue[rp][32:22]!=previous_y)begin
      use_previous<=have_row && queue[rp][32:22]=={1'b0,previous_y}+12'd1;
      previous_count<=written;written<=0;bank<=~bank;left_cursor<=0;scan_pos<=0;
      have_row<=1;previous_y<=queue[rp][32:22];
      state<=have_row && written!=0 && queue[rp][32:22]=={1'b0,previous_y}+12'd1 ? READ_L:ALLOC;
     end else begin
      scan_pos<=left_cursor;
      state<=use_previous && left_cursor<previous_count ? READ_L:ALLOC;
     end
    end else if(finished)begin collect_index<=0;sort_index<=1;state<=JOIN_LOAD;end
    READ_L:state<=READ_R;
    READ_R:begin {old_label,old_left}<=store_q[14:0];state<=COMPARE;end
    COMPARE:begin
     if({1'b0,old_left}>{1'b0,b}+12'd1)state<=ALLOC;
     else if({1'b0,store_q[10:0]}+12'd1<{1'b0,a})begin
      left_cursor<=scan_pos+1'b1;
      if(scan_pos+1'b1>=previous_count)state<=ALLOC;
      else begin scan_pos<=scan_pos+1'b1;state<=READ_L;end
     end else state<=MERGE;
    end
    MERGE:begin
     if(!have_root)begin root<=other_root;have_root<=1;end
     else if(other_root!=root)begin
      used[other_root]<=0;
      for(i=0;i<16;i=i+1)if(allocated[i] && alias_of[i]==other_root)alias_of[i]<=root;
     end
     if(scan_pos+1'b1>=previous_count)state<=ALLOC;
     else begin scan_pos<=scan_pos+1'b1;state<=READ_L;end
    end
    ALLOC:begin
     if(have_root)begin
      state<=WRITE_L;
     end else begin free_index<=0;state<=FIND_SLOT;end
    end
    FIND_SLOT:begin
     // Reuse labels of small, completed specks once neither row can refer to them.
     if(free_now)begin
      root<=free_index;used[free_index]<=1;allocated[free_index]<=1;alias_of[free_index]<=free_index;
      state<=WRITE_L;
     end else if(free_index==15)begin discard_run<=1;overflow<=1;state<=WRITE_L;end
     else free_index<=free_index+1'b1;
    end
    WRITE_L:state<=WRITE_R;
    WRITE_R:begin
     if(!discard_run)begin
      if(written<32)begin written<=written+1'b1;label_row[root]<=row_y;end
      else overflow<=1;
     end
     state<=NEXT;
    end
    JOIN_LOAD:begin box_a<=current_bounds;box_b<=other_bounds;state<=JOIN_TEST;end
    JOIN_TEST:begin swap_pending<=join_candidate;state<=JOIN_STORE;end
    JOIN_STORE:begin
     if(join_fragments)begin
      used[sort_index]<=0;
      // Retest the union against other fragments of the same stroke.
      collect_index<=0;sort_index<=1;state<=JOIN_LOAD;
     end else if(sort_index!=15)begin sort_index<=sort_index+1'b1;state<=JOIN_LOAD;end
     else if(collect_index==14)begin collect_index<=0;state<=COLLECT;end
     else begin collect_index<=collect_index+1'b1;sort_index<=collect_index+2'd2;state<=JOIN_LOAD;end
    end
    COLLECT:begin box_a<=current_bounds;state<=COLLECT_TEST;end
    COLLECT_TEST:begin swap_pending<=plausible;state<=COLLECT_STORE;end
    COLLECT_STORE:begin
     if(swap_pending)begin
      if(count<MAX_DIGITS)begin
       count<=count+1'b1;
      end else overflow<=1;
     end
     if(collect_index==15)begin sort_index<=0;pass_index<=0;state<=SORT_LOAD;end
     else begin collect_index<=collect_index+1'b1;state<=COLLECT;end
    end
    SORT_LOAD:if(count<2 || pass_index>=count-1)state<=FINISH;
      else begin
       box_a<=boxes[sort_index*44+:44];box_b<=boxes[(sort_index+1'b1)*44+:44];state<=SORT_PAIR;
      end
    SORT_PAIR:begin swap_pending<=swap;state<=SORT_WRITE;end
    SORT_WRITE:begin
     if(sort_index+2>=count)begin sort_index<=0;pass_index<=pass_index+1'b1;end
     else sort_index<=sort_index+1'b1;
     state<=SORT_LOAD;
    end
    FINISH:begin done<=1;state<=IDLE;end
    default:state<=IDLE;
   endcase
  end
 end
endmodule
`endif
