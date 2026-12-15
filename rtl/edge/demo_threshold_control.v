// SW2 cycles 8..16; SW3 selects full-screen original or binary edge view.
module demo_threshold_control #(
    parameter DEBOUNCE_MAX = 22'd2799999,
    parameter MIN_THRESHOLD = 11'd8,
    parameter MAX_THRESHOLD = 11'd16,
    parameter DEFAULT_THRESHOLD = 11'd8
)(
    input wire clk, rst_n,
    input wire key_inc_n, key_dec_n, frame_vs,
    output reg [10:0] requested_threshold, active_threshold,
    output reg requested_view, active_view
);
    (* async_reg="true" *) reg [2:0] reset_release;
    always @(posedge clk or negedge rst_n)
        if(!rst_n) reset_release<=0;
        else reset_release<={reset_release[1:0],1'b1};
    wire control_rst_n=reset_release[2];
    wire threshold_press, view_press;
    key_debounce #(.CNT_MAX(DEBOUNCE_MAX)) u_inc(
        .clk(clk),.rst_n(control_rst_n),.key_in(key_inc_n),.key_press(threshold_press));
    key_debounce #(.CNT_MAX(DEBOUNCE_MAX)) u_dec(
        .clk(clk),.rst_n(control_rst_n),.key_in(key_dec_n),.key_press(view_press));
    reg frame_vs_d;
    always @(posedge clk or negedge control_rst_n) begin
        if(!control_rst_n) begin
            requested_threshold<=DEFAULT_THRESHOLD;
            active_threshold<=DEFAULT_THRESHOLD;
            requested_view<=0;active_view<=0;frame_vs_d<=0;
        end else begin
            frame_vs_d<=frame_vs;
            if(threshold_press)
                requested_threshold <= requested_threshold>=MAX_THRESHOLD ?
                                       MIN_THRESHOLD : requested_threshold+11'd1;
            if(view_press) requested_view<=~requested_view;
            // Both changes become active together, once per source frame.
            if(frame_vs && !frame_vs_d) begin
                active_threshold<=requested_threshold;
                active_view<=requested_view;
            end
        end
    end
endmodule
