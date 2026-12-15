`ifndef MEDIAN9_V
`define MEDIAN9_V
// Exact median of nine, odd/even transposition sorting network (9 stages).
// Every comparator has its own pipeline register: one pixel per clock.
module median9 #(parameter WIDTH=1920,EXTERNAL_HISTORY=0,FLAT_SMOOTH=0)(
 input wire clk,rst_n,in_valid,
 input wire [7:0] gray_in,
 input wire [15:0] x_in,y_in,
 output wire [7:0] pixel,
 output wire valid,
 output wire [15:0] x_out,y_out,
 output wire hist_re,hist_we,output wire [15:0] hist_ra,hist_wa,
 output wire [15:0] hist_wdata,input wire [15:0] hist_rdata
);
 wire [7:0] a,b,c,d,e,f,g,h,i;
 wire wvalid;wire [15:0] wx,wy;
 line_buffer_3x3 #(.DW(8),.WIDTH(WIDTH),.INPUT_BORDER(0),.EXTERNAL_HISTORY(EXTERNAL_HISTORY)) u_window(
 .clk(clk),.rst_n(rst_n),.de(in_valid),.din(gray_in),.x_in(x_in),.y_in(y_in),
 .w00(a),.w01(b),.w02(c),.w10(d),.w11(e),.w12(f),.w20(g),.w21(h),.w22(i),
 .win_valid(wvalid),.win_x(wx),.win_y(wy),.hist_re(hist_re),.hist_we(hist_we),
 .hist_ra(hist_ra),.hist_wa(hist_wa),.hist_wdata(hist_wdata),.hist_rdata(hist_rdata));
 reg [7:0] values[0:9][0:8];
 reg [9:0] valids;
 reg [15:0] xs[0:9],ys[0:9];
 always @(posedge clk) begin
   values[0][0]<=a;values[0][1]<=b;values[0][2]<=c;
   values[0][3]<=d;values[0][4]<=e;values[0][5]<=f;
   values[0][6]<=g;values[0][7]<=h;values[0][8]<=i;
   xs[0]<=wx;ys[0]<=wy;
 end
 always @(posedge clk or negedge rst_n)
   if(!rst_n) valids<=0;else valids<={valids[8:0],wvalid};
 genvar st;
 generate for(st=1;st<=9;st=st+1) begin: stage
   localparam PHASE=(st-1)%2;
   integer k;
   always @(posedge clk) begin
     xs[st]<=xs[st-1];ys[st]<=ys[st-1];
     for(k=0;k<9;k=k+1) values[st][k]<=values[st-1][k];
     for(k=PHASE;k<8;k=k+2) begin
       values[st][k]<=values[st-1][k]<=values[st-1][k+1] ? values[st-1][k]:values[st-1][k+1];
       values[st][k+1]<=values[st-1][k]<=values[st-1][k+1] ? values[st-1][k+1]:values[st-1][k];
     end
   end
 end endgenerate
 // In flat neighborhoods, averaging the central five order statistics
 // reduces residual grain without averaging across a high-contrast boundary.
 // Exact median remains available to the standalone median and PCB path.
 generate if(FLAT_SMOOTH)begin: flat_smooth
   wire [10:0] sum={3'b0,values[9][2]}+{3'b0,values[9][3]}+{3'b0,values[9][4]}+
                  {3'b0,values[9][5]}+{3'b0,values[9][6]};
   reg [7:0] q;reg v;reg [15:0] x,y;
   always @(posedge clk)begin
     q<=values[9][6]-values[9][2]<=8'd12 ? (sum+11'd2)/5:values[9][4];
     x<=xs[9];y<=ys[9];
   end
   always @(posedge clk or negedge rst_n)if(!rst_n)v<=0;else v<=valids[9];
   assign pixel=q;assign valid=v;assign x_out=x;assign y_out=y;
 end else begin
   assign pixel=values[9][4];assign valid=valids[9];assign x_out=xs[9];assign y_out=ys[9];
 end endgenerate
endmodule
`endif
