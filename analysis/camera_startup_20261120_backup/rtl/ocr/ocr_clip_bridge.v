`ifndef OCR_CLIP_BRIDGE_V
`define OCR_CLIP_BRIDGE_V
//Coherent seek/status mailboxes; each side locally releases asynchronous reset.
module ocr_clip_bridge(input wire core_clk,video_clk,rst_n,
 input wire command_valid,input wire [3:0] command_id,
 input wire [8:0] core_count,core_display_index,input wire core_recording,core_display_valid,
 input wire seek_valid,input wire [8:0] seek_index,output wire seek_ready,
 output reg core_seek_valid,output reg [8:0] core_seek_index,
 output wire [8:0] saved_count,display_index,output wire recording,display_valid);
 reg authorized,seen;
 reg toggle;reg [8:0] requested;wire [9:0] received;wire request_settled;
 digit_mailbox #(.W(10)) requests(.src_clk(video_clk),.dst_clk(core_clk),.rst_n(rst_n),.value({toggle,requested}),.snapshot(received),.settled(request_settled));
 wire [20:0] displayed;
 digit_mailbox #(.W(21)) status_transfer(.src_clk(core_clk),.dst_clk(video_clk),.rst_n(rst_n),.value({authorized,core_count,core_recording,core_display_valid,core_display_index}),.snapshot(displayed),.settled());
 assign {saved_count,recording,display_valid,display_index}=displayed[19:0];
 assign seek_ready=request_settled && displayed[20];
 (* async_reg="true" *)reg [2:0] core_release,video_release;
 always @(posedge core_clk or negedge rst_n)if(!rst_n)core_release<=0;else core_release<={core_release[1:0],1'b1};
 always @(posedge video_clk or negedge rst_n)if(!rst_n)video_release<=0;else video_release<={video_release[1:0],1'b1};
 always @(posedge video_clk or negedge video_release[2])begin
  if(!video_release[2])begin toggle<=0;requested<=0;end
  else if(seek_valid && seek_ready)begin toggle<=!toggle;requested<=seek_index;end
 end
 always @(posedge core_clk or negedge core_release[2])begin
  if(!core_release[2])begin authorized<=0;seen<=0;core_seek_valid<=0;core_seek_index<=0;end
  else begin
   core_seek_valid<=0;
   if(received[9]!=seen)begin
    seen<=received[9];
    if(authorized && !core_recording && received[8:0]<core_count)begin core_seek_valid<=1;core_seek_index<=received[8:0];end
   end
   if(command_valid)begin
    if(command_id==8)authorized<=1;
    else if(command_id!=4 && command_id!=5)begin authorized<=0;core_seek_valid<=0;end
   end
  end
 end
endmodule
module digit_mailbox #(parameter W=20)(input wire src_clk,dst_clk,rst_n,input wire [W-1:0] value,output reg [W-1:0] snapshot,output wire settled);
 (* async_reg="true" *)reg [2:0] src_release,dst_release,rs,as_;
 reg request,ack;reg [W-1:0] payload,last;
 always @(posedge src_clk or negedge rst_n)if(!rst_n)src_release<=0;else src_release<={src_release[1:0],1'b1};
 always @(posedge dst_clk or negedge rst_n)if(!rst_n)dst_release<=0;else dst_release<={dst_release[1:0],1'b1};
 assign settled=request==as_[2] && value==last && src_release[2];
 always @(posedge src_clk or negedge src_release[2])begin
  if(!src_release[2])begin request<=0;payload<=0;last<=0;as_<=0;end
  else begin as_<={as_[1:0],ack};if(request==as_[2] && value!=last)begin payload<=value;last<=value;request<=!request;end end
 end
 always @(posedge dst_clk or negedge dst_release[2])begin
  if(!dst_release[2])begin snapshot<=0;ack<=0;rs<=0;end
  else begin rs<={rs[1:0],request};if(rs[2]!=ack)begin snapshot<=payload;ack<=rs[2];end end
 end
endmodule
`endif
