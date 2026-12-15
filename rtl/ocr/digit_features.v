`ifndef DIGIT_FEATURES_V
`define DIGIT_FEATURES_V
// Normalize the largest component's box to a grid of stroke occupancy.
// Majority coverage preserves the shape of holes and bars in thick ink.
module digit_features(
 input wire clk,rst_n,start,frame_start,in_valid,ink,
 input wire [10:0] x,y,input wire [43:0] box,
 output reg done,feature_valid,output reg [5:0] feature_index,output reg [3:0] feature_value);
 localparam IDLE=0,ARM=1,SCAN=2,FINISH=3,COMMIT=4,SELECT_GRID=5,EMIT=6;
 localparam COUNT_BITS=17;
 reg [2:0] state;
 reg [10:0] x0,y0;
 reg [11:0] width_,height_;
 wire [11:0] xl[0:8],yl[0:8];
 wire [7:0] extra_x,extra_y;
 reg [7:0] wider,taller;
 always @(posedge clk)begin
  wider<=extra_x;taller<=extra_y;
 end
 for(genvar k=0;k<=8;k=k+1)begin: boundaries
  assign xl[k]={1'b0,x0}+((width_*k+7)>>3);
  assign yl[k]={1'b0,y0}+((height_*k+7)>>3);
  if(k<8)begin: extra_pixel
   assign extra_x[k]=((width_[2:0]*(k+1)+7)>>3)!=((width_[2:0]*k+7)>>3);
   assign extra_y[k]=((height_[2:0]*(k+1)+7)>>3)!=((height_[2:0]*k+7)>>3);
  end
 end
 reg [2:0] bin_x,bin_y;
 integer j;
 always @(*)begin
  bin_x=0;bin_y=0;
  for(j=1;j<8;j=j+1)begin
   if(x>=xl[j])bin_x=j;
   if(y>=yl[j])bin_y=j;
  end
 end
 // Integer bin widths/heights differ by at most one; four area values suffice.
 wire [8:0] cell_w=width_[11:3],cell_h=height_[11:3];
 reg [COUNT_BITS-1:0] base_area;
 reg [COUNT_BITS-1:0] half_area[0:3];
 always @(posedge clk)begin
  base_area<=cell_w*cell_h;
  half_area[0]<=(base_area+1'b1)>>1;
  half_area[1]<=(base_area+cell_h+1'b1)>>1;
  half_area[2]<=(base_area+cell_w+1'b1)>>1;
  half_area[3]<=(base_area+cell_w+cell_h+2'd2)>>1;
 end

 reg sample_valid,sample_ink,have_row;
 reg [2:0] sample_x,sample_y,row;
 reg [5:0] emit_index;
 reg [63:0] occupancy,sparse_occupancy;
 reg [6:0] dense_sum;
 reg dense_wide,use_sparse;
 wire thin_box={width_,2'b00}<={2'd0,height_};
 wire changed_row=sample_valid && have_row && sample_y!=row;
 wire [7:0] dense_cells,lit_cells,sparse_cells;
 for(genvar k=0;k<8;k=k+1)begin: column_counts
  reg [COUNT_BITS-1:0] count;
  wire hit=sample_valid && sample_ink && sample_x==k;
  wire [1:0] area_index={taller[row],wider[k]};
  assign lit_cells[k]=count!=0;
  assign sparse_cells[k]=(count>=2) || (thin_box && lit_cells[k]);
  assign dense_cells[k]=lit_cells[k] && count>=half_area[area_index];
  always @(posedge clk)begin
   if(state==IDLE && start)count<=0;
   else if(changed_row)count<={{(COUNT_BITS-1){1'b0}},hit};
   else if(hit)count<=count+1'b1;
  end
 end
 // Save each finished band before reducing the cell decisions or writing
 // the occupancy banks. Counts for the next band can begin on this clock.
 reg row_pending;
 reg [2:0] finished_row;
 reg [7:0] finished_dense,finished_lit,finished_sparse;
 wire save_row=changed_row || (state==FINISH && have_row);
 always @(posedge clk)if(save_row)begin
  finished_row<=row;
  finished_dense<=dense_cells;finished_lit<=lit_cells;finished_sparse<=sparse_cells;
 end
 wire [7:0] finished_cells=(|finished_dense) ? finished_dense:finished_lit;
 function [3:0] population(input [7:0] bits);
  integer i;
  begin population=0;for(i=0;i<8;i=i+1)population=population+bits[i];end
 endfunction
 wire [3:0] dense_in_row=population(finished_dense);
 wire [63:0] selected_cells=use_sparse ? sparse_occupancy:occupancy;
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
   state<=IDLE;x0<=0;y0<=0;width_<=0;height_<=0;sample_valid<=0;sample_ink<=0;
   sample_x<=0;sample_y<=0;have_row<=0;row<=0;emit_index<=0;occupancy<=0;
   sparse_occupancy<=0;dense_sum<=0;dense_wide<=0;use_sparse<=0;row_pending<=0;
   done<=0;feature_valid<=0;feature_index<=0;feature_value<=0;
  end else begin
   done<=0;feature_valid<=0;
   sample_valid<=state==SCAN && in_valid && x>=x0 && x<xl[8] && y>=y0 && y<yl[8];
   sample_ink<=ink;sample_x<=bin_x;sample_y<=bin_y;
   row_pending<=save_row;
   if(row_pending)begin
    occupancy[{finished_row,3'b000}+:8]<=finished_cells;
    sparse_occupancy[{finished_row,3'b000}+:8]<=finished_sparse;
    dense_sum<=dense_sum+{3'b0,dense_in_row};
    dense_wide<=dense_wide || dense_in_row>=6;
   end
   if(sample_valid)begin row<=sample_y;have_row<=1;end
   case(state)
    IDLE:if(start)begin
     x0<=box[10:0];y0<=box[32:22];
     width_<={1'b0,box[21:11]}-{1'b0,box[10:0]}+1'b1;
     height_<={1'b0,box[43:33]}-{1'b0,box[32:22]}+1'b1;
     occupancy<=0;sparse_occupancy<=0;dense_sum<=0;dense_wide<=0;
     have_row<=0;state<=ARM;
    end
    ARM:if(frame_start)state<=SCAN;
    SCAN:if(frame_start)state<=FINISH;
    FINISH:state<=COMMIT;
    COMMIT:state<=SELECT_GRID;
    SELECT_GRID:begin
     // Very thin glyphs rarely cover half of a cell. Preserve their
     // one- or two-pixel occupancy and use the sparse stroke rules.
     use_sparse<=have_row && dense_sum<=15 && !dense_wide;
     emit_index<=0;state<=EMIT;
    end
    EMIT:begin
     feature_valid<=1;feature_index<=emit_index;
     feature_value<={2'd0,use_sparse,selected_cells[emit_index]};
     if(emit_index==63)begin done<=1;state<=IDLE;end
     else emit_index<=emit_index+1'b1;
    end
    default:state<=IDLE;
   endcase
  end
 end
endmodule
`endif
