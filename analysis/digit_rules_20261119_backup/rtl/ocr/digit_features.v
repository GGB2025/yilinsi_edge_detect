`ifndef DIGIT_FEATURES_V
`define DIGIT_FEATURES_V
// Rasterize an isolated candidate into a small occupancy grid. Two ink
// pixels mark a cell; narrow digit 1 retains single-pixel-wide strokes.
module digit_features(
 input wire clk,rst_n,start,frame_start,in_valid,ink,
 input wire [10:0] x,y,input wire [43:0] box,
 output reg done,feature_valid,output reg [5:0] feature_index,output reg [3:0] feature_value);
 localparam IDLE=0,ARM=1,SCAN=2,EMIT=3;
 reg [1:0] state;
 reg [10:0] x0,y0;
 reg [11:0] width_,height_;
 wire [11:0] xl[0:8],yl[0:8];
 genvar k;
 generate for(k=0;k<=8;k=k+1)begin: boundaries
  assign xl[k]={1'b0,x0}+((width_*k+7)>>3);
  assign yl[k]={1'b0,y0}+((height_*k+7)>>3);
 end endgenerate
 reg [2:0] bin_x,bin_y;
 integer j;
 always @(*)begin
  bin_x=0;bin_y=0;
  for(j=1;j<8;j=j+1)begin
   if(x>=xl[j])bin_x=j;
   if(y>=yl[j])bin_y=j;
  end
 end
 reg take;
 reg [5:0] cell_bin,emit_index;
 reg [63:0] hit_once,hit_twice;
 wire narrow={width_,2'b00}<={2'd0,height_};
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
   state<=IDLE;x0<=0;y0<=0;width_<=0;height_<=0;take<=0;cell_bin<=0;emit_index<=0;
   hit_once<=0;hit_twice<=0;done<=0;feature_valid<=0;feature_index<=0;feature_value<=0;
  end else begin
   done<=0;feature_valid<=0;
   take<=state==SCAN && in_valid && ink && x>=x0 && x<xl[8] && y>=y0 && y<yl[8];
   cell_bin<={bin_y,bin_x};
   if(take)begin hit_once[cell_bin]<=1'b1;hit_twice[cell_bin]<=hit_once[cell_bin];end
   case(state)
    IDLE:if(start)begin
     x0<=box[10:0];y0<=box[32:22];
     width_<={1'b0,box[21:11]}-{1'b0,box[10:0]}+1'b1;
     height_<={1'b0,box[43:33]}-{1'b0,box[32:22]}+1'b1;
     hit_once<=0;hit_twice<=0;state<=ARM;
    end
    ARM:if(frame_start)state<=SCAN;
    SCAN:if(frame_start)begin emit_index<=0;state<=EMIT;end
    EMIT:begin
     feature_valid<=1;feature_index<=emit_index;
     feature_value<={3'd0,narrow ? hit_once[emit_index]:hit_twice[emit_index]};
     if(emit_index==63)begin done<=1;state<=IDLE;end
     else emit_index<=emit_index+1'b1;
    end
   endcase
  end
 end
endmodule
`endif
