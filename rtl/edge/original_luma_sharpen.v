`ifndef ORIGINAL_LUMA_SHARPEN_V
`define ORIGINAL_LUMA_SHARPEN_V
// Display-only, horizontal five-tap luminance unsharp mask. Six-clock
// matching RGB/control latency in enabled and bypass modes; no line RAM.
module original_luma_sharpen(input wire clk,rst_n,enable,in_hs,in_vs,in_de,
 input wire [7:0] in_r,in_g,in_b,
 output reg out_hs,out_vs,out_de,output reg [7:0] out_r,out_g,out_b);
 reg [23:0] p0,p1,p2,p3,filtered;
 reg [7:0] y0,y1,y2,y3;
 reg [3:0] hs,vs,de;reg fh,fv,fd,vs_last,frame_enable;
 function [7:0] luma(input [7:0] r,g,b);
 reg [9:0] s;begin s={2'b0,r}+{1'b0,g,1'b0}+{2'b0,b}+10'd2;luma=s[9:2];end endfunction
 wire [7:0] yn=luma(in_r,in_g,in_b);
 reg [7:0] lo,hi;reg [12:0] blurred;
 reg signed [14:0] residual_a,raw_b,limited_c;
 reg [7:0] center_a,lo_a,hi_a,center_b,lo_b,hi_b;
 reg [23:0] pixel_a,pixel_b,pixel_c;
 reg [2:0] control_a,control_b,control_c;
 reg valid_a,valid_b,valid_c;
 reg signed [14:0] raw_delta,limited_delta;
 always @(*)begin
  lo=y3;hi=y3;
  if(y2<lo)lo=y2;if(y2>hi)hi=y2;
  if(y1<lo)lo=y1;if(y1>hi)hi=y1;
  if(y0<lo)lo=y0;if(y0>hi)hi=y0;
  if(yn<lo)lo=yn;if(yn>hi)hi=yn;
  blurred={5'd0,y3}+({5'd0,y2}<<2)+({5'd0,y1}<<2)+({5'd0,y1}<<1)+({5'd0,y0}<<2)+{5'd0,yn};
  raw_delta=residual_a<0 ? -(((-residual_a)*3+16)>>>5):((residual_a*3+16)>>>5);
  if(hi_a-lo_a<12 || (residual_a<32 && residual_a> -32))raw_delta=0;
  limited_delta=raw_b;
  if(limited_delta>12)limited_delta=12;else if(limited_delta< -12)limited_delta=-12;
  if($signed({7'd0,center_b})+limited_delta>$signed({7'd0,hi_b}))limited_delta=$signed({7'd0,hi_b})-$signed({7'd0,center_b});
  if($signed({7'd0,center_b})+limited_delta<$signed({7'd0,lo_b}))limited_delta=$signed({7'd0,lo_b})-$signed({7'd0,center_b});
 end
 function [7:0] adjust(input [7:0] c,input signed [14:0] d);
 reg signed [15:0] z;begin z=$signed({8'd0,c})+d;adjust=z<0 ? 0:z>255 ? 255:z[7:0];end endfunction
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin p0<=0;p1<=0;p2<=0;p3<=0;y0<=0;y1<=0;y2<=0;y3<=0;hs<=0;vs<=0;de<=0;fh<=0;fv<=0;fd<=0;vs_last<=0;frame_enable<=0;filtered<=0;out_hs<=0;out_vs<=0;out_de<=0;out_r<=0;out_g<=0;out_b<=0;residual_a<=0;raw_b<=0;limited_c<=0;center_a<=0;lo_a<=0;hi_a<=0;center_b<=0;lo_b<=0;hi_b<=0;pixel_a<=0;pixel_b<=0;pixel_c<=0;control_a<=0;control_b<=0;control_c<=0;valid_a<=0;valid_b<=0;valid_c<=0;end
  else begin
   vs_last<=in_vs;if(in_vs && !vs_last)frame_enable<=enable;
   p0<={in_r,in_g,in_b};p1<=p0;p2<=p1;p3<=p2;
   y0<=yn;y1<=y0;y2<=y1;y3<=y2;
   hs<={hs[2:0],in_hs};vs<={vs[2:0],in_vs};de<={de[2:0],in_de};
   // Separate kernel, gain, envelope limiting and RGB application paths.
   residual_a<=$signed({3'd0,y1,4'd0})-$signed({2'd0,blurred});center_a<=y1;lo_a<=lo;hi_a<=hi;
   pixel_a<=p1;control_a<={hs[1],vs[1],de[1]};valid_a<=frame_enable && (&de) && in_de;
   raw_b<=raw_delta;center_b<=center_a;lo_b<=lo_a;hi_b<=hi_a;pixel_b<=pixel_a;control_b<=control_a;valid_b<=valid_a;
   limited_c<=limited_delta;pixel_c<=pixel_b;control_c<=control_b;valid_c<=valid_b;
   {fh,fv,fd}<=control_c;
   filtered<=valid_c ? {adjust(pixel_c[23:16],limited_c),adjust(pixel_c[15:8],limited_c),adjust(pixel_c[7:0],limited_c)}:pixel_c;
   out_hs<=fh;out_vs<=fv;out_de<=fd;{out_r,out_g,out_b}<=filtered;
  end
 end
endmodule
`endif
