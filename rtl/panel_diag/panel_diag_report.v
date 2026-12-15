// Capture a persistent wait without skipping commands or claiming completion.
module panel_diag_report #(
    parameter STALL_CYCLES=500000000,
    parameter PULSE_CYCLES=20000000,
    parameter RUNTIME_SETTLE_CYCLES=100000000,
    parameter FIFO_STALL_CYCLES=1000000
)(input wire clk,rst_n,done,video_ready,
  input wire [3:0] config_state,
  input wire [15:0] config_addr,
  input wire [31:0] config_status,
  input wire awvalid,wvalid,
  input wire [31:0] ip_debug,
  output wire led_init_on,led_video_on,
  output reg [3:0] fault_code);
reg [15:0] last_addr;
reg [28:0] stall_count;
reg [24:0] pulse_count;
reg [5:0] slot;
reg queue_fault;
reg [26:0] runtime_count;
reg [19:0] fifo_full_count;
wire [5:0] pulse_end={fault_code,1'b0};
always @(posedge clk or negedge rst_n) begin
 if(!rst_n) begin last_addr<=0;stall_count<=0;fault_code<=0;queue_fault<=0;pulse_count<=0;slot<=0;runtime_count<=0;fifo_full_count<=0;end
 else begin
  // Ignore normal startup transients and FIFO-empty intervals in blanking.
  // Only continuous FIFO-full, unsupported type or BTA timeout are faults.
  if(!video_ready) begin runtime_count<=0;fifo_full_count<=0;end
  else if(runtime_count<RUNTIME_SETTLE_CYCLES) runtime_count<=runtime_count+1'b1;
  else if(done && fault_code==0) begin
   if(ip_debug[3]) fault_code<=10;
   else if(ip_debug[2]) fault_code<=9;
   else if(ip_debug[0]) begin
    if(fifo_full_count==FIFO_STALL_CYCLES-1) fault_code<=8;
    else fifo_full_count<=fifo_full_count+1'b1;
   end else fifo_full_count<=0;
  end
  if(done || config_addr!=last_addr) begin stall_count<=0;last_addr<=config_addr;end
  else if(stall_count<STALL_CYCLES) stall_count<=stall_count+1'b1;
  if(!done && fault_code==0 && stall_count==STALL_CYCLES-1) begin
   queue_fault<=config_status[11:10]!=0;
   if(config_status[11:10]!=0) fault_code<=6;
   else case(config_state)
    1:fault_code<=awvalid ? 1 : (wvalid ? 2 : 3);
    4:fault_code<=3;
    9:fault_code<=4;
    11:fault_code<=5;
    default:fault_code<=7;
   endcase
  end
  if(fault_code==0) begin pulse_count<=0;slot<=0;end
  else if(pulse_count==PULSE_CYCLES-1) begin
   pulse_count<=0;slot<=slot==pulse_end+9 ? 0:slot+1'b1;
  end else pulse_count<=pulse_count+1'b1;
 end
end
assign led_init_on=fault_code!=0 ? (slot<pulse_end && !slot[0]) : done;
assign led_video_on=video_ready || (!done && fault_code!=0 && queue_fault);
endmodule
