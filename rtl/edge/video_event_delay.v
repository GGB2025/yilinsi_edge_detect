`ifndef VIDEO_EVENT_DELAY_V
`define VIDEO_EVENT_DELAY_V
// Delay sparse video control transitions instead of storing three bits for
// every blanking/pixel clock. <=4 ordinary HS/DE changes per raster line.
module video_event_delay #(parameter DELAY=25584,DEPTH=128,SHORT_DELAY=0)(
 input wire clk,rst_n,short_mode,
 input wire [2:0] control_in,
 output reg [2:0] control_out,
 output reg overflow
);
 localparam PB=$clog2(DEPTH);
 localparam TB=$clog2(DELAY*2+2);
 reg [TB-1:0] clock_time;
 reg [TB+2:0] events[0:DEPTH-1];
 reg [TB+2:0] head_event;
 reg [PB-1:0] wr_ptr,rd_ptr;
 reg [PB:0] count;
 reg [2:0] previous;reg mode;
 wire change_mode=SHORT_DELAY!=0 && control_in[2] && short_mode!=mode;
 reg head_valid;
 wire pop=count!=0 && head_valid && head_event[TB+2:3]==clock_time;
 wire push=control_in!=previous;
 wire [PB-1:0] next_rd=rd_ptr+pop;
 wire [TB-1:0] due_time=clock_time+(SHORT_DELAY!=0 && mode ? SHORT_DELAY:DELAY);
 always @(posedge clk) begin
   head_event<=events[next_rd];
   if(rst_n && !change_mode && push && count<DEPTH) events[wr_ptr]<={due_time,control_in};
 end
 always @(posedge clk or negedge rst_n) begin
   if(!rst_n) begin mode<=0;clock_time<=0;wr_ptr<=0;rd_ptr<=0;count<=0;previous<=0;control_out<=0;overflow<=0;head_valid<=0;end
   else if(change_mode)begin
     mode<=short_mode;clock_time<=0;wr_ptr<=0;rd_ptr<=0;count<=0;previous<=0;control_out<=0;head_valid<=0;
   end else begin
     clock_time<=clock_time+1'b1;previous<=control_in;
     // RAM contents are uninitialized. Never use an unknown head to calculate
     // its own prefetch address. Also guard read-during-write after last pop.
     head_valid<=count!=0 && !(pop && count==1);
     if(push && count==DEPTH && !pop) overflow<=1;
     if(push && count<DEPTH) wr_ptr<=wr_ptr+1'b1;
     if(pop) begin rd_ptr<=rd_ptr+1'b1;control_out<=head_event[2:0];end
     case({push && count<DEPTH,pop})
       2'b10: count<=count+1'b1;
       2'b01: count<=count-1'b1;
       default:;
     endcase
   end
 end
endmodule
`endif
