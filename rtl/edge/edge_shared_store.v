`ifndef EDGE_SHARED_STORE_V
`define EDGE_SHARED_STORE_V
// Four 20-bit banks. In local-binary mode these form one 80-bit gray cache.
// Otherwise their disjoint regions serve losslessly packed RGB, the original
// Canny/PCB line histories, component histories, and packed edge pixels.
module edge_shared_store #(parameter WIDTH=1920,COLOR_BANKS=13)(
 input wire clk,tile_mode,
 input wire tile_we,input wire [15:0] tile_wa,tile_ra,input wire [79:0] tile_data,output wire [79:0] tile_q,
 input wire color_we,input wire [15:0] color_wa,color_ra,input wire [79:0] color_data,output wire [79:0] color_q,
 input wire [3:0] hr,hw,input wire [63:0] hra,hwa,input wire [81:0] hd,output wire [81:0] hq,
 input wire cr,cw,input wire [15:0] cra,cwa,input wire [27:0] cd,output wire [27:0] cq,
 input wire ew,input wire [15:0] ewa,era,input wire [15:0] ed,output wire [15:0] eq
);
 localparam HD=1<<$clog2(WIDTH),CD=((COLOR_BANKS*((WIDTH+4)/5)+511)/512)*512;
 wire [19:0] q0[0:3],q1[0:3],q2[0:3];
 reg [1:0] region_d;
 always @(posedge clk)region_d<=tile_ra<CD ? 0:tile_ra<CD+HD ? 1:2;
 genvar a;
 generate for(a=0;a<4;a=a+1)begin: bank
  localparam BD=a==2 ? HD/2:HD;
  reg [19:0] history_a[0:HD-1],history_b[0:BD-1];
  wire [19:0] r0;reg [19:0] r1,r2;
  wire ar=a==0 ? hr[0]:a==1 ? hr[1]:a==2 ? hr[2]:hr[3];
  wire aw=a==0 ? hw[0]:a==1 ? hw[1]:a==2 ? hw[2]:hw[3];
  wire [15:0] ara=a==3 ? hra[48+:16]:hra[a*16+:16];
  wire [15:0] awa=a==3 ? hwa[48+:16]:hwa[a*16+:16];
  wire [19:0] ad=a==3 ? {6'd0,hd[68+:14]}:{4'd0,hd[a*16+:16]};
  wire br=a==0 ? hr[3]:a==2 ? 1'b1:cr;
  wire bw=a==0 ? hw[3]:a==2 ? ew:cw;
  wire [15:0] bra=a==0 ? hra[48+:16]:a==2 ? era:cra;
  wire [15:0] bwa=a==0 ? hwa[48+:16]:a==2 ? ewa:cwa;
  wire [19:0] bd=a==0 ? hd[48+:20]:a==1 ? cd[19:0]:a==2 ? {4'd0,ed}:{12'd0,cd[27:20]};
  wire tr0=tile_ra<CD,tr1=tile_ra>=CD && tile_ra<CD+HD;
  wire tw0=tile_wa<CD,tw1=tile_wa>=CD && tile_wa<CD+HD;
  wire [15:0] ra0=tile_mode ? (tr0 ? tile_ra:0):color_ra;
  wire [15:0] wa0=tile_mode ? (tw0 ? tile_wa:0):color_wa;
  wire [15:0] ra1=tile_mode ? (tr1 ? tile_ra-CD:0):ara;
  wire [15:0] wa1=tile_mode ? (tw1 ? tile_wa-CD:0):awa;
  wire [15:0] ra2=tile_mode ? (tile_ra>=CD+HD ? tile_ra-CD-HD:0):bra;
  wire [15:0] wa2=tile_mode ? (tile_wa>=CD+HD ? tile_wa-CD-HD:0):bwa;
  localparam NB=CD/512;
  wire [19:0] rgb_q[0:NB-1];reg [15:0] rgb_block;
  always @(posedge clk)if(tile_mode ? tr0:1'b1)rgb_block<=ra0>>9;
  for(genvar z=0;z<NB;z=z+1)begin: rgb_block_ram
   reg [19:0] pixels[0:511];reg [19:0] qr;
   always @(posedge clk)begin
    if((tile_mode ? tr0:1'b1) && (ra0>>9)==z)qr<=pixels[ra0[8:0]];
    if((tile_mode ? tile_we && tw0:color_we) && (wa0>>9)==z)
     pixels[wa0[8:0]]<=tile_mode ? tile_data[a*20+:20]:color_data[a*20+:20];
   end
   assign rgb_q[z]=qr;
  end
  assign r0=rgb_q[rgb_block];
  always @(posedge clk)begin
   if(tile_mode ? tr1:ar)r1<=history_a[ra1[$clog2(HD)-1:0]];
   if(tile_mode ? tile_ra>=CD+HD:br)r2<=history_b[ra2[$clog2(BD)-1:0]];
   if(tile_mode ? tile_we && tw1:aw)history_a[wa1[$clog2(HD)-1:0]]<=tile_mode ? tile_data[a*20+:20]:ad;
   if(tile_mode ? tile_we && tile_wa>=CD+HD:bw)history_b[wa2[$clog2(BD)-1:0]]<=tile_mode ? tile_data[a*20+:20]:bd;
  end
  assign q0[a]=r0;assign q1[a]=r1;assign q2[a]=r2;
  assign color_q[a*20+:20]=r0;
  assign tile_q[a*20+:20]=region_d==0 ? r0:region_d==1 ? r1:r2;
 end endgenerate
 assign hq={q1[3][13:0],q2[0],q1[2][15:0],q1[1][15:0],q1[0][15:0]};
 assign cq={q2[3][7:0],q2[1]};assign eq=q2[2][15:0];
endmodule
`endif
