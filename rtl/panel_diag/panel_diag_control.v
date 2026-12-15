// Standalone panel bring-up: old/new profile switch and link reinitialization.
module panel_diag_control #(
    parameter DEBOUNCE_MAX=22'd1999999,
    parameter RESET_CYCLES=2000000,
    parameter SETTLE_CYCLES=33554432,
    parameter VIDEO_DELAY_CYCLES=20000000
)(
    input wire clk,rst_n,key_next_n,key_retry_n,config_done,
    output reg profile_new,
    output wire link_reset_n,config_reset_n,video_ready
);
    (* async_reg="true" *) reg [2:0] reset_pipe;
    always @(posedge clk or negedge rst_n)
        if(!rst_n) reset_pipe<=0;else reset_pipe<={reset_pipe[1:0],1'b1};
    wire reset_n=reset_pipe[2];
    wire next_press,retry_press;
    key_debounce #(.CNT_MAX(DEBOUNCE_MAX)) u_next(.clk(clk),.rst_n(reset_n),.key_in(key_next_n),.key_press(next_press));
    key_debounce #(.CNT_MAX(DEBOUNCE_MAX)) u_retry(.clk(clk),.rst_n(reset_n),.key_in(key_retry_n),.key_press(retry_press));
    reg [1:0] state;
    reg [25:0] count;
    always @(posedge clk or negedge reset_n) begin
        if(!reset_n) begin state<=0;count<=0;profile_new<=0;end
        else if(next_press || retry_press) begin
            state<=0;count<=0;
            if(next_press) profile_new<=~profile_new;
        end else case(state)
            0:if(count==RESET_CYCLES-1) begin state<=1;count<=0;end else count<=count+1'b1;
            1:if(count==SETTLE_CYCLES-1) begin state<=2;count<=0;end else count<=count+1'b1;
            2:if(!config_done) count<=0;else if(count<VIDEO_DELAY_CYCLES) count<=count+1'b1;
            default:begin state<=0;count<=0;end
        endcase
    end
    assign link_reset_n=reset_n && state!=0;
    assign config_reset_n=reset_n && state==2;
    assign video_ready=reset_n && state==2 && config_done && count==VIDEO_DELAY_CYCLES;
endmodule
