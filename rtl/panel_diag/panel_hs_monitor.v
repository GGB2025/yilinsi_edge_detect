// Observe IP high-speed output enables, not merely the raster's DE signal.
// This does not measure the pins electrically or confirm reception by a panel.
module panel_hs_monitor #(parameter QUIET_CYCLES=12500000)(
 input wire clk,rst_n,clock_enable,
 input wire [3:0] data_enable,
 output wire active);
reg [23:0] quiet_count;
always @(posedge clk or negedge rst_n) begin
 if(!rst_n) quiet_count<=QUIET_CYCLES;
 else if(clock_enable && &data_enable) quiet_count<=0;
 else if(quiet_count<QUIET_CYCLES) quiet_count<=quiet_count+1'b1;
end
assign active=rst_n && quiet_count<QUIET_CYCLES;
endmodule
