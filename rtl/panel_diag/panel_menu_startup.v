// Short SW3 presses remain menu confirmations; one long hold selects a panel.
module panel_menu_startup #(
 parameter HOLD_CYCLES=200000000,RESET_CYCLES=2000000,
 parameter SETTLE_CYCLES=33554432,VIDEO_DELAY_CYCLES=20000000
)(input wire clk,rst_n,key_profile_n,config_done,
 output reg [1:0] profile_id,
 output wire link_reset_n,config_reset_n,video_ready,menu_confirm_n);
(* async_reg="true" *) reg [2:0] reset_pipe,key_pipe;
always @(posedge clk or negedge rst_n)
 if(!rst_n) begin reset_pipe<=0;key_pipe<=7;end
 else begin reset_pipe<={reset_pipe[1:0],1'b1};key_pipe<={key_pipe[1:0],key_profile_n};end
wire reset_n=reset_pipe[2];
reg [27:0] hold_count;
reg held,profile_press;
always @(posedge clk or negedge reset_n) begin
 if(!reset_n) begin hold_count<=0;held<=0;profile_press<=0;end
 else begin
  profile_press<=0;
  if(key_pipe[2]) begin hold_count<=0;held<=0;end
  else if(!held) begin
   if(hold_count==HOLD_CYCLES-1) begin held<=1;hold_count<=0;profile_press<=1;end
   else hold_count<=hold_count+1'b1;
  end
 end
end
reg [1:0] state;
reg [25:0] count;
always @(posedge clk or negedge reset_n) begin
 // Boot with the vendor J7 panel sequence. Alternate tables remain
 // available through the existing long SW3 diagnostic press.
 if(!reset_n) begin profile_id<=1;state<=0;count<=0;end
 else if(profile_press) begin profile_id<=profile_id==2 ? 0:profile_id+1'b1;state<=0;count<=0;end
 else case(state)
  0:if(count==RESET_CYCLES-1) begin state<=1;count<=0;end else count<=count+1'b1;
  1:if(count==SETTLE_CYCLES-1) begin state<=2;count<=0;end else count<=count+1'b1;
  2:if(!config_done) count<=0;else if(count<VIDEO_DELAY_CYCLES) count<=count+1'b1;
  default:begin state<=0;count<=0;end
 endcase
end
assign link_reset_n=reset_n && state!=0;
assign config_reset_n=reset_n && state==2;
assign video_ready=reset_n && state==2 && config_done && count==VIDEO_DELAY_CYCLES;
assign menu_confirm_n=key_profile_n || held || profile_press;
endmodule
