`ifndef BINARY_CLOSE3_V
`define BINARY_CLOSE3_V
module binary_morph3 #(parameter WIDTH=1920,HEIGHT=1080,BORDER=12,DILATE=1)(
 input wire clk,rst_n,in_valid,in_bit,input wire [15:0] in_x,in_y,
 output reg out_valid,out_bit,output reg [15:0] out_x,out_y,output reg out_support);
 localparam L=WIDTH-2*BORDER;
 // No reset on the row shifts: the first two rows overwrite stale contents.
 // Sequential accesses infer logic SRL8 cells, not scarce block RAM.
 reg [L-1:0] row1,row2;
 wire t=row2[L-1],m=row1[L-1];
 reg t1,t2,m1,m2,b1,b2;
 wire [8:0] window_bits={t2,t1,t,m2,m1,m,b2,b1,in_bit};
 // Permit a newly closed pixel only at a one-pixel straight gap. Requiring
 // exactly two opposite neighbours excludes thick interiors and tiny holes.
 wire supported=window_bits[4] || window_bits==9'b010000010 ||
  window_bits==9'b000101000 || window_bits==9'b100000001 || window_bits==9'b001000100;
 always @(posedge clk)if(rst_n && in_valid)begin row1<={row1[L-2:0],in_bit};row2<={row2[L-2:0],row1[L-1]};end
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin t1<=0;t2<=0;m1<=0;m2<=0;b1<=0;b2<=0;out_valid<=0;out_bit<=0;out_x<=0;out_y<=0;out_support<=0;end
  else begin
   out_valid<=0;
   if(in_valid)begin
    t2<=t1;t1<=t;m2<=m1;m1<=m;b2<=b1;b1<=in_bit;
    out_valid<=in_x>=BORDER+2 && in_x<WIDTH-BORDER && in_y>=BORDER+2 && in_y<HEIGHT-BORDER;
    out_bit<=DILATE ? |window_bits:&window_bits;out_x<=in_x-1'b1;out_y<=in_y-1'b1;out_support<=supported;
   end
  end
 end
endmodule
module binary_close3 #(parameter WIDTH=1920,HEIGHT=1080,BORDER=12)(
 input wire clk,rst_n,in_valid,in_bit,input wire [15:0] in_x,in_y,
 output wire out_valid,out_bit,output wire [15:0] out_x,out_y);
 wire dv,db,support,closed_bit;wire [15:0] dx,dy;
 // Match the centre of the erosion window, counting valid pixels only. The
 // guard adds no raster latency and uses SRL cells, with no new block RAM.
 localparam L=WIDTH-2*(BORDER+1);
 reg [L:0] support_history;reg support_d;
 always @(posedge clk)if(rst_n && dv)support_history<={support_history[L-1:0],support};
 always @(posedge clk or negedge rst_n)if(!rst_n)support_d<=0;else if(dv)support_d<=support_history[L];
 assign out_bit=closed_bit && support_d;
 binary_morph3 #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.BORDER(BORDER),.DILATE(1)) dilation(.clk(clk),.rst_n(rst_n),.in_valid(in_valid),.in_bit(in_bit),.in_x(in_x),.in_y(in_y),.out_valid(dv),.out_bit(db),.out_x(dx),.out_y(dy),.out_support(support));
 binary_morph3 #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.BORDER(BORDER+1),.DILATE(0)) erosion(.clk(clk),.rst_n(rst_n),.in_valid(dv),.in_bit(db),.in_x(dx),.in_y(dy),.out_valid(out_valid),.out_bit(closed_bit),.out_x(out_x),.out_y(out_y));
endmodule
`endif
