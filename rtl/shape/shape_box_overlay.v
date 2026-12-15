`ifndef SHAPE_BOX_OVERLAY_V
`define SHAPE_BOX_OVERLAY_V
// Grid boxes are packed {min_x,min_y,max_x,max_y}, seven bits per field.
// Latch complete results at output VS; draw only on the original (left) panel.
// Both raster control and RGB advance by exactly two clocks.
module shape_box_overlay #(parameter WIDTH=1920,HEIGHT=1080,BLOCK=24,LINE_W=2)(
 input wire clk,rst_n,in_hs,in_vs,in_de,input wire [7:0] in_r,in_g,in_b,
 input wire enable,split_layout,box_valid,input wire [2:0] box_status,
 input wire motion_enable,motion_layout,
 input wire digit_enable,digit_native,input wire [3:0] digit_count,input wire [439:0] digit_boxes,
 input wire [27:0] circle_box_grid,rectangle_box_grid,
 output wire [11:0] circle_label_x,circle_label_y,rectangle_label_x,rectangle_label_y,
 output reg out_hs,out_vs,out_de,output reg [7:0] out_r,out_g,out_b
);
 reg [11:0] x,y;reg de_last,vs_last;
 reg [11:0] cx0,cy0,cx1,cy1,rx0,ry0,rx1,ry1;reg circle_on,rectangle_on;
 assign circle_label_x=cx0;assign circle_label_y=cy0;
 assign rectangle_label_x=rx0;assign rectangle_label_y=ry0;
 reg motion_frame;
 reg [10:0] motion_x0,motion_x1,motion_y0,motion_y1;
 reg [18:0] motion_count;
 // Debayer/detail taps span the join between the two RAW panels. Mask the
 // narrow right-panel guard after interpolation so a bright static left
 // image cannot create a false white seam or a false motion box.
 wire motion_inside=x>=WIDTH/2+4 && x<WIDTH-4 && y>=HEIGHT/4+4 && y<3*HEIGHT/4-4;
 wire motion_pixel=in_de && motion_frame && motion_inside && in_r[7] && in_g[7] && in_b[7];
 wire [10:0] motion_x=x-WIDTH/2;
 wire motion_good=motion_count>=64 && motion_count<(WIDTH/2)*(HEIGHT/2)*3/4;
 function [11:0] to_x;
 input [6:0] cell_;input upper,split_;reg [15:0] p;
 begin p=upper ? ({9'd0,cell_}+16'd1)*BLOCK-1:{9'd0,cell_}*BLOCK;to_x=split_ ? p>>1:p;end
 endfunction
 function [11:0] to_y;
 input [6:0] cell_;input upper,split_;reg [15:0] p;
 begin p=upper ? ({9'd0,cell_}+16'd1)*BLOCK-1:{9'd0,cell_}*BLOCK;to_y=split_ ? HEIGHT/4+(p>>1):p;end
 endfunction
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
   x<=0;y<=0;de_last<=0;vs_last<=0;circle_on<=0;rectangle_on<=0;
   cx0<=0;cy0<=0;cx1<=0;cy1<=0;rx0<=0;ry0<=0;rx1<=0;ry1<=0;
   motion_frame<=0;motion_x0<=WIDTH/2-1;motion_x1<=0;motion_y0<=HEIGHT-1;motion_y1<=0;motion_count<=0;
  end else begin
   de_last<=in_de;vs_last<=in_vs;
   if(in_vs)begin x<=0;y<=0;end
   else begin if(in_de)x<=x+1'b1;else x<=0;if(de_last && !in_de)y<=y+1'b1;end
   if(in_vs && !vs_last)begin
    motion_frame<=(motion_enable===1'b1) && (motion_layout===1'b1);
    motion_count<=0;motion_x0<=WIDTH/2-1;motion_x1<=0;motion_y0<=HEIGHT-1;motion_y1<=0;
    circle_on<=(motion_enable===1'b1) ? motion_frame && (motion_layout===1'b1) && motion_good:
       enable && box_valid && (box_status==3 || box_status==5);
    rectangle_on<=!(motion_enable===1'b1) && enable && box_valid && (box_status==4 || box_status==5);
    cx0<=(motion_enable===1'b1) ? motion_x0:to_x(circle_box_grid[27:21],0,split_layout);
    cy0<=(motion_enable===1'b1) ? motion_y0:to_y(circle_box_grid[20:14],0,split_layout);
    cx1<=(motion_enable===1'b1) ? motion_x1:to_x(circle_box_grid[13:7],1,split_layout);
    cy1<=(motion_enable===1'b1) ? motion_y1:to_y(circle_box_grid[6:0],1,split_layout);
    rx0<=to_x(rectangle_box_grid[27:21],0,split_layout);ry0<=to_y(rectangle_box_grid[20:14],0,split_layout);
    rx1<=to_x(rectangle_box_grid[13:7],1,split_layout);ry1<=to_y(rectangle_box_grid[6:0],1,split_layout);
   end else if(motion_pixel)begin
    if(motion_count!=19'h7ffff)motion_count<=motion_count+1'b1;
    if(motion_x<motion_x0)motion_x0<=motion_x;if(motion_x>motion_x1)motion_x1<=motion_x;
    if(y<motion_y0)motion_y0<=y;if(y>motion_y1)motion_y1<=y;
   end
  end
 end
 function box_hit;
 input [11:0] px,py,x0,y0,x1,y1;
 begin box_hit=px>=x0 && px<=x1 && py>=y0 && py<=y1 &&
   (px<x0+LINE_W || px+LINE_W>x1 || py<y0+LINE_W || py+LINE_W>y1);end
 endfunction
 reg [9:0] digit_enabled;
 wire [9:0] digit_hit;
 wire [11:0] digit_x=digit_native ? x:x-WIDTH/4;
 // The right OCR panel stays binary. Draw boxes at the equivalent
 // panel-local coordinates in the left copy of the held frame.
 wire native_split=digit_native && split_layout;
 wire [11:0] digit_y=digit_native && !native_split ? y:y-HEIGHT/4;
 genvar k;
 generate for(k=0;k<10;k=k+1)begin: ocr_outline
  wire [43:0] bounds=digit_boxes[k*44+:44];
  wire [11:0] x0={1'b0,bounds[10:0]},x1={1'b0,bounds[21:11]};
  wire [11:0] y0={1'b0,bounds[32:22]},y1={1'b0,bounds[43:33]};
  always @(posedge clk or negedge rst_n)
   if(!rst_n)digit_enabled[k]<=0;
   else if(in_vs && !vs_last)digit_enabled[k]<=digit_enable && k<digit_count;
  assign digit_hit[k]=digit_enabled[k] && (!native_split || x<WIDTH/2) &&
   (((digit_x==x0 || digit_x==x1) && digit_y>=y0 && digit_y<=y1) ||
    ((digit_y==y0 || digit_y==y1) && digit_x>=x0 && digit_x<=x1));
 end endgenerate
 reg c_hit,r_hit,digit_hit_d,motion_box1,h1,v1,d1;reg [23:0] rgb1;
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin c_hit<=0;r_hit<=0;digit_hit_d<=0;motion_box1<=0;h1<=0;v1<=0;d1<=0;rgb1<=0;out_hs<=0;out_vs<=0;out_de<=0;out_r<=0;out_g<=0;out_b<=0;end
  else begin
   c_hit<=in_de && circle_on && box_hit(x,y,cx0,cy0,cx1,cy1);
   r_hit<=in_de && rectangle_on && box_hit(x,y,rx0,ry0,rx1,ry1);
   digit_hit_d<=in_de && (|digit_hit);
   motion_box1<=motion_frame;
   h1<=in_hs;v1<=in_vs;d1<=in_de;
   rgb1<=motion_frame && x>=WIDTH/2 && !motion_inside ? 24'd0:{in_r,in_g,in_b};
   out_hs<=h1;out_vs<=v1;out_de<=d1;
   {out_r,out_g,out_b}<=!d1 ? 24'd0:c_hit ? (motion_box1 ? 24'hff0000:24'h00ff40):r_hit ? 24'hffd000:digit_hit_d ? 24'h00e0ff:rgb1;
  end
 end
endmodule
`endif
