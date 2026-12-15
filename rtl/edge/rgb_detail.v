`ifndef RGB_DETAIL_V
`define RGB_DETAIL_V
// One-pixel lookahead. Smooth only small variations, sharpen moderate detail
// by a bounded amount, and leave strong transitions and line ends unchanged.
module rgb_detail #(parameter RED_GAIN=288,GREEN_GAIN=256,BLUE_GAIN=304)(
 input wire clk,rst_n,in_hs,in_vs,in_de,input wire [7:0] r,g,b,
 output reg out_hs,out_vs,out_de,output reg [7:0] out_r,out_g,out_b
);
 reg [23:0] left,center;reg hs,vs,de,left_valid;
 reg [23:0] filtered;reg filtered_hs,filtered_vs,filtered_de;
 function [7:0] enhance;
  input [7:0] l,c,rr;
  reg [7:0] dl,dr;reg [9:0] smooth;
  reg signed [10:0] detail,delta,result;
  begin
   dl=c>=l ? c-l:l-c;dr=c>=rr ? c-rr:rr-c;
   smooth={2'b0,l}+{1'b0,c,1'b0}+{2'b0,rr}+10'd2;
   detail=$signed({2'b00,c,1'b0})-$signed({3'b000,l})-$signed({3'b000,rr});
   if(dl<6 && dr<6)result=smooth>>2;
   else if(dl>96 || dr>96)result=c;
   else begin
    delta=detail<0 ? (detail+11'sd3)>>>2:detail>>>2;
    if(delta>8)delta=8;else if(delta< -8)delta=-8;
    result=$signed({3'b000,c})+delta;
   end
   enhance=result<0 ? 0:result>255 ? 255:result;
  end
 endfunction
 function [7:0] balance;
  input [7:0] value;input integer gain;
  reg [17:0] scaled;
  begin scaled=value*gain+128;balance=scaled>=18'd65280 ? 255:scaled[15:8];end
 endfunction
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin left<=0;center<=0;hs<=0;vs<=0;de<=0;left_valid<=0;filtered<=0;filtered_hs<=0;filtered_vs<=0;filtered_de<=0;out_hs<=0;out_vs<=0;out_de<=0;out_r<=0;out_g<=0;out_b<=0;end
  else begin
   left<=center;center<={r,g,b};hs<=in_hs;vs<=in_vs;de<=in_de;left_valid<=de;
   filtered_hs<=hs;filtered_vs<=vs;filtered_de<=de;
   out_hs<=filtered_hs;out_vs<=filtered_vs;out_de<=filtered_de;
   out_r<=balance(filtered[23:16],RED_GAIN);out_g<=balance(filtered[15:8],GREEN_GAIN);out_b<=balance(filtered[7:0],BLUE_GAIN);
   if(de && in_de && left_valid)begin
    filtered<={enhance(left[23:16],center[23:16],r),enhance(left[15:8],center[15:8],g),enhance(left[7:0],center[7:0],b)};
   end else filtered<=center;
  end
 end
endmodule
`endif
