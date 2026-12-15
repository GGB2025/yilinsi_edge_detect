`ifndef CANNY_THIN_WINDOW_V
`define CANNY_THIN_WINDOW_V
// Two Guo-Hall iteration pairs on the center of a 9x9 neighborhood.
// Deletes boundary pixels only. This is bounded thinning, not convergence.
// Formula cross-check: OpenCV ximgproc/src/thinning.cpp, Guo-Hall branch.
module canny_thin_window(input wire clk,input wire [224:0] window_bits,output wire center);
 function keep_pixel;
 input [8:0] p;input phase;
 reg p2,p3,p4,p5,p6,p7,p8,p9;reg [2:0] c,n1,n2,n;reg m;
 begin
   p2=p[1];p3=p[2];p4=p[5];p5=p[8];p6=p[7];p7=p[6];p8=p[3];p9=p[0];
   c={2'b0,(!p2 && (p3 || p4))}+{2'b0,(!p4 && (p5 || p6))}+
     {2'b0,(!p6 && (p7 || p8))}+{2'b0,(!p8 && (p9 || p2))};
   n1={2'b0,(p9 || p2)}+{2'b0,(p3 || p4)}+{2'b0,(p5 || p6)}+{2'b0,(p7 || p8)};
   n2={2'b0,(p2 || p3)}+{2'b0,(p4 || p5)}+{2'b0,(p6 || p7)}+{2'b0,(p8 || p9)};
   n=n1<n2 ? n1:n2;
   m=phase ? ((p2 || p3 || !p5) && p4):((p6 || p7 || !p9) && p8);
   keep_pixel=p[4] && !(c==1 && n>=2 && n<=3 && !m);
 end endfunction
 wire [80:0] stage0;
 genvar a,b,s,y,x,dy,dx;
 generate for(a=0;a<9;a=a+1)begin: src_y
   for(b=0;b<9;b=b+1)begin: src_x
     assign stage0[a*9+b]=window_bits[(a+3)*15+b+3];
   end
 end
 for(s=0;s<4;s=s+1)begin: thin
   localparam IN_SIDE=9-s*2,OUT_SIDE=IN_SIDE-2;
   wire [IN_SIDE*IN_SIDE-1:0] source;
   reg [OUT_SIDE*OUT_SIDE-1:0] result;
   if(s==0)assign source=stage0;else assign source=thin[s-1].result;
   for(y=0;y<OUT_SIDE;y=y+1)begin: row
     for(x=0;x<OUT_SIDE;x=x+1)begin: col
       wire [8:0] neighborhood;
       for(dy=0;dy<3;dy=dy+1)begin: ny
         for(dx=0;dx<3;dx=dx+1)begin: nx
           assign neighborhood[dy*3+dx]=source[(y+dy)*IN_SIDE+x+dx];
         end
       end
       always @(posedge clk)result[y*OUT_SIDE+x]<=keep_pixel(neighborhood,s%2);
     end
   end
 end endgenerate
 assign center=thin[3].result[0];
endmodule
`endif
