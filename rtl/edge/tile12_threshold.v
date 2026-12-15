`ifndef TILE12_THRESHOLD_V
`define TILE12_THRESHOLD_V
// Every12x12 region has its own same-frame noise and background-gradient
// metadata. Bilinear interpolation is continuous across the region grid.
module tile12_threshold #(parameter WIDTH=1920,HEIGHT=1080)(
 input wire clk,rst_n,enable,split_layout,in_valid,keep,
 input wire [10:0] magnitude,base_threshold,input wire [15:0] x,y,
 input wire [31:0] tile_score,input wire tile_ready,
 output wire [13:0] tile_index,output wire [6:0] tile_row,output reg [6:0] prefetch_row,
 output reg valid,output reg [1:0] edge_class,output reg [15:0] out_x,out_y);
 localparam COLS=WIDTH/12,ROWS=HEIGHT/12;
 //Coordinates are11-bit on the1080p raster. Select/clamp before scaling,
 //so the140MHz fraction path does not contain17-bit subtract/compare chains.
 wire [10:0] sx=split_layout ? ((x[10:0]<WIDTH/2 ? x[10:0]:x[10:0]-11'(WIDTH/2))<<1)-x[0]:x[10:0];
 wire [10:0] sy=!split_layout ? y[10:0]:y<HEIGHT/4 ? 11'd0:y>=3*HEIGHT/4 ? 11'(HEIGHT-1):((y[10:0]-11'(HEIGHT/4))<<1)-(y[0]^1'((HEIGHT/4)%2));
 // floor(n/12)=floor((n>>2)*171/512), exact for the 1080p coordinate range.
 wire [17:0] col_product=sx[10:2]*9'd171,row_product=sy[10:2]*9'd171;
 wire [7:0] raw_col=col_product[16:9];wire [6:0] raw_row=row_product[15:9];
 wire [7:0] col=(WIDTH%12)==0 ? raw_col:raw_col>=COLS ? COLS-1:raw_col;wire [6:0] row=(HEIGHT%12)==0 ? raw_row:raw_row>=ROWS ? ROWS-1:raw_row;
 wire [8:0] dx4=sx[10:2]-col*9'd3,dy4=sy[10:2]-row*9'd3;
 wire [10:0] rx={dx4,sx[1:0]},ry={dy4,sy[1:0]};
 assign tile_index=row*COLS+col;assign tile_row=row;
 reg [3:0] fx0,fy0,fx_meta,fy_meta,fx1,fy1,fy2;
 reg [3:0] n00,n01,n10,n11,s00,s01,s10,s11;
 reg [8:0] ntop2,nbottom2,stop2,sbottom2;
 reg [11:0] wn3,ws3,num_n4,num_s4;
 reg [27:0] product_n4,product_s4;
 reg [5:0] qn5;reg [7:0] qs5;reg [11:0] rn5,rs5;
 reg [10:0] high6,low6;
 reg [7:0] vp,kp,ap,rp;
 reg [10:0] mag[0:7],base[0:7];reg [15:0] px[0:7],py[0:7];integer j;
 wire [5:0] noise_add=qn5+(rn5>=72);
 wire [5:0] noise_extra=noise_add>=8 ? noise_add:6'd0;
 wire [7:0] shadow_add=qs5+(rs5>=18);
 // Use the shadow score to raise the strong-seed threshold. Preserve
 // the weaker side of a real contour for the existing hysteresis stage.
 wire adapt_here=ap[6] && rp[6];
 wire [10:0] base_low=base[6]-(base[6]>>2);
 wire [11:0] raw_high={1'b0,base[6]}+{4'd0,shadow_add}+{6'd0,noise_add}+{6'd0,noise_extra};
 wire [11:0] raw_low={1'b0,base_low}+{5'd0,shadow_add[7:1]}+{6'd0,noise_add}+{7'd0,noise_extra[5:1]};
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
   prefetch_row<=0;fx0<=0;fy0<=0;fx_meta<=0;fy_meta<=0;fx1<=0;fy1<=0;fy2<=0;n00<=0;n01<=0;n10<=0;n11<=0;s00<=0;s01<=0;s10<=0;s11<=0;
   ntop2<=0;nbottom2<=0;stop2<=0;sbottom2<=0;wn3<=0;ws3<=0;num_n4<=0;num_s4<=0;product_n4<=0;product_s4<=0;qn5<=0;qs5<=0;rn5<=0;rs5<=0;high6<=8;low6<=6;vp<=0;kp<=0;ap<=0;rp<=0;valid<=0;edge_class<=0;out_x<=0;out_y<=0;
   for(j=0;j<8;j=j+1)begin mag[j]<=0;base[j]<=0;px[j]<=0;py[j]<=0;end
  end else begin
   if(enable && in_valid)prefetch_row<=row;
   // query RAM reads the same coordinates on this edge; score/ready arrive after the registered address,at stage2.
   fx0<=rx>=12 ? 11:rx[3:0];fy0<=ry>=12 ? 11:ry[3:0];
   n00<=tile_score[3:0];n01<=tile_score[11:8];n10<=tile_score[19:16];n11<=tile_score[27:24];
   s00<=tile_score[7:4];s01<=tile_score[15:12];s10<=tile_score[23:20];s11<=tile_score[31:28];fx_meta<=fx0;fy_meta<=fy0;fx1<=fx_meta;fy1<=fy_meta;
   ntop2<=n00*(5'd12-fx1)+n01*fx1;nbottom2<=n10*(5'd12-fx1)+n11*fx1;
   stop2<=s00*(5'd12-fx1)+s01*fx1;sbottom2<=s10*(5'd12-fx1)+s11*fx1;fy2<=fy1;
   wn3<=ntop2*(5'd12-fy2)+nbottom2*fy2;ws3<=stop2*(5'd12-fy2)+sbottom2*fy2;
   num_n4<=wn3+36;product_n4<=(wn3+12'd36)*16'd910;
   num_s4<=ws3+9;product_s4<=(ws3+12'd9)*16'd3640;
   qn5<=product_n4>>16;rn5<=num_n4-(product_n4>>16)*72;
   qs5<=product_s4>>16;rs5<=num_s4-(product_s4>>16)*18;
   high6<=!adapt_here ? base[6]:raw_high[11] ? 11'h7ff:raw_high[10:0];
   low6<=!adapt_here ? base_low:raw_low[11] ? 11'h7ff:raw_low[10:0];
   vp<={vp[6:0],in_valid};kp<={kp[6:0],keep};ap<={ap[6:0],enable};
   rp[0]<=0;rp[1]<=0;rp[2]<=tile_ready;for(j=3;j<8;j=j+1)rp[j]<=rp[j-1];
   mag[0]<=magnitude;base[0]<=base_threshold;px[0]<=x;py[0]<=y;
   for(j=1;j<8;j=j+1)begin mag[j]<=mag[j-1];base[j]<=base[j-1];px[j]<=px[j-1];py[j]<=py[j-1];end
   valid<=vp[7];out_x<=px[7];out_y<=py[7];
   edge_class<=!kp[7] ? 0:mag[7]>=high6 ? 2:mag[7]>=low6 ? 1:0;
  end
 end
endmodule
`endif
