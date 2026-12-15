`ifndef DIGIT_REGIONS_V
`define DIGIT_REGIONS_V
// Streaming 8-connected run labeling. Return only the root with the most ink.
module digit_regions #(parameter WIDTH=1920,HEIGHT=1080)(
 input wire clk,rst_n,start,frame_start,in_valid,ink,input wire [10:0] x,y,
 input wire [15:0] store_q,
 output wire [6:0] store_ra,store_wa,output wire store_we,output wire [15:0] store_data,
 output reg done,overflow,found,output reg [43:0] largest_box);
 localparam IDLE=0,ARM=1,NEXT=2,READ_L=3,READ_R=4,COMPARE=5,MERGE=6,
            WRITE_L=7,WRITE_R=8,ALLOC=9,FIND_SLOT=10,MERGE_COMMIT=11,
            COLLECT=12,FINISH=13,ACCUMULATE=14,EVICT=15;
 localparam AREA_BITS=$clog2(WIDTH*HEIGHT+1);
 reg [3:0] state;
 reg scanning,finished,run_active;
 reg [10:0] first_x,last_x,run_y;
 wire sample=scanning && !frame_start && in_valid && ink;
 wire close_run=scanning && run_active &&
                (frame_start || !in_valid || !ink || y!=run_y || x>{1'b0,last_x}+12'd1);
 reg [32:0] queue[0:7];
 reg [2:0] wp,rp;
 reg [3:0] queued;
 wire pop=state==NEXT && queued!=0;
 wire push=close_run && (queued<8 || pop);

 reg [10:0] a,b,row_y,previous_y;
 reg have_row,bank,use_previous;
 reg [5:0] written,previous_count,scan_pos,left_cursor;
 reg [10:0] old_left;
 reg [3:0] old_label,root,slot,merge_source;
 reg [3:0] alias_of[0:15];
 reg [10:0] label_row[0:15];
 reg [15:0] used,allocated;
 reg have_root,discard_run;

 assign store_ra={~bank,scan_pos[4:0],state==READ_R};
 assign store_wa={bank,written[4:0],state==WRITE_R};
 assign store_we=(state==WRITE_L || state==WRITE_R) && written<32 && !discard_run;
 assign store_data=state==WRITE_L ? {1'b0,root,a}:{5'd0,b};
 wire [3:0] other_root=alias_of[old_label];
 wire [3:0] read_slot=state==FIND_SLOT || state==COLLECT ? slot:root;
 wire [43:0] bounds[0:15];
 wire [AREA_BITS-1:0] area[0:15];
 wire [43:0] current_bounds=bounds[read_slot],merge_bounds=bounds[other_root];
 wire [AREA_BITS-1:0] current_area=area[read_slot];
 wire can_reuse=!allocated[slot] ||
  (!used[slot] && {1'b0,label_row[slot]}+12'd1<row_y) ||
  (used[slot] && {1'b0,current_bounds[43:33]}+12'd1<row_y);
 wire new_root=(state==FIND_SLOT && can_reuse && !used[slot]) || state==EVICT;
 wire merge_root=state==MERGE_COMMIT;
 wire add_run=state==ACCUMULATE;
 wire [3:0] write_slot=new_root ? slot:root;
 reg [11:0] run_length;
 reg [AREA_BITS-1:0] add_left,add_right;
 reg [43:0] pending_bounds;
 wire [43:0] write_bounds=new_root ? {row_y,row_y,b,a}:pending_bounds;
 wire [AREA_BITS-1:0] write_area=new_root ? run_length:add_left+add_right;

 // Compare completed roots before recycling their labels and after the scan.
 reg candidate_valid;
 reg [43:0] candidate_box;
 reg [AREA_BITS-1:0] candidate_area,largest_area;
 integer i;
 for(genvar k=0;k<16;k=k+1)begin: label_bank
  reg [43:0] box;
  reg [AREA_BITS-1:0] size_;
  always @(posedge clk)if((new_root || merge_root || add_run) && write_slot==k)begin
   box<=write_bounds;
   size_<=write_area;
  end
  assign bounds[k]=box;
  assign area[k]=size_;
 end
 always @(posedge clk)if(push)queue[wp]<={run_y,last_x,first_x};

 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
   state<=IDLE;scanning<=0;finished<=0;run_active<=0;first_x<=0;last_x<=0;run_y<=0;
   wp<=0;rp<=0;queued<=0;done<=0;overflow<=0;found<=0;largest_box<=0;largest_area<=0;
   a<=0;b<=0;row_y<=0;previous_y<=0;have_row<=0;bank<=0;use_previous<=0;
   written<=0;previous_count<=0;scan_pos<=0;left_cursor<=0;old_left<=0;old_label<=0;
   root<=0;slot<=0;merge_source<=0;allocated<=0;used<=0;have_root<=0;discard_run<=0;
   run_length<=0;add_left<=0;add_right<=0;pending_bounds<=0;
   candidate_valid<=0;candidate_box<=0;candidate_area<=0;
  end else begin
   done<=0;candidate_valid<=0;
   if(candidate_valid && (!found || candidate_area>largest_area))begin
    found<=1;largest_box<=candidate_box;largest_area<=candidate_area;
   end
   if(push)wp<=wp+1'b1;
   if(pop)rp<=rp+1'b1;
   case({push,pop})
    2'b10:queued<=queued+1'b1;
    2'b01:queued<=queued-1'b1;
    default:;
   endcase
   if(scanning)begin
    if(close_run)begin run_active<=0;if(!push)overflow<=1;end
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
     overflow<=0;found<=0;largest_area<=0;used<=0;allocated<=0;
     have_row<=0;written<=0;previous_count<=0;left_cursor<=0;state<=NEXT;
    end
    NEXT:if(pop)begin
     {row_y,b,a}<=queue[rp];have_root<=0;discard_run<=0;
     run_length<={1'b0,queue[rp][21:11]}-{1'b0,queue[rp][10:0]}+1'b1;
     if(!have_row || queue[rp][32:22]!=previous_y)begin
      use_previous<=have_row && queue[rp][32:22]=={1'b0,previous_y}+12'd1;
      previous_count<=written;written<=0;bank<=~bank;left_cursor<=0;scan_pos<=0;
      have_row<=1;previous_y<=queue[rp][32:22];
      state<=have_row && written!=0 && queue[rp][32:22]=={1'b0,previous_y}+12'd1 ? READ_L:ALLOC;
     end else begin
      scan_pos<=left_cursor;
      state<=use_previous && left_cursor<previous_count ? READ_L:ALLOC;
     end
    end else if(finished)begin slot<=0;state<=COLLECT;end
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
     if(have_root && other_root!=root)begin
      merge_source<=other_root;add_left<=current_area;add_right<=area[other_root];
      pending_bounds<={
       current_bounds[43:33]>merge_bounds[43:33] ? current_bounds[43:33]:merge_bounds[43:33],
       current_bounds[32:22]<merge_bounds[32:22] ? current_bounds[32:22]:merge_bounds[32:22],
       current_bounds[21:11]>merge_bounds[21:11] ? current_bounds[21:11]:merge_bounds[21:11],
       current_bounds[10:0]<merge_bounds[10:0] ? current_bounds[10:0]:merge_bounds[10:0]};
      state<=MERGE_COMMIT;
     end else begin
      root<=other_root;have_root<=1;
      if(scan_pos+1'b1>=previous_count)state<=ALLOC;
      else begin scan_pos<=scan_pos+1'b1;state<=READ_L;end
     end
    end
    MERGE_COMMIT:begin
     used[merge_source]<=0;
     for(i=0;i<16;i=i+1)if(allocated[i] && alias_of[i]==merge_source)alias_of[i]<=root;
     if(scan_pos+1'b1>=previous_count)state<=ALLOC;
     else begin scan_pos<=scan_pos+1'b1;state<=READ_L;end
    end
    ALLOC:if(have_root)begin
     // Count the new run once, even if it joined several previous roots.
     add_left<=current_area;add_right<=run_length;
     pending_bounds<={row_y,current_bounds[32:22],
       b>current_bounds[21:11] ? b:current_bounds[21:11],
       a<current_bounds[10:0] ? a:current_bounds[10:0]};
     state<=ACCUMULATE;
    end else begin slot<=0;state<=FIND_SLOT;end
    ACCUMULATE:state<=WRITE_L;
    FIND_SLOT:if(can_reuse)begin
     if(used[slot])begin
      candidate_valid<=1;candidate_area<=current_area;candidate_box<=current_bounds;
      state<=EVICT;
     end else begin
      root<=slot;used[slot]<=1;allocated[slot]<=1;alias_of[slot]<=slot;state<=WRITE_L;
     end
    end else if(slot==15)begin discard_run<=1;overflow<=1;state<=WRITE_L;end
    else slot<=slot+1'b1;
    EVICT:begin root<=slot;alias_of[slot]<=slot;state<=WRITE_L;end
    WRITE_L:state<=WRITE_R;
    WRITE_R:begin
     if(!discard_run)begin
      if(written<32)begin written<=written+1'b1;label_row[root]<=row_y;end
      else overflow<=1;
     end
     state<=NEXT;
    end
    COLLECT:begin
     candidate_valid<=used[slot];candidate_area<=current_area;candidate_box<=current_bounds;
     if(slot==15)state<=FINISH;else slot<=slot+1'b1;
    end
    FINISH:begin done<=1;state<=IDLE;end
    default:state<=IDLE;
   endcase
  end
 end
endmodule
`endif
