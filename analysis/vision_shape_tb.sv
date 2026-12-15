`timescale 1ns/1ps
module vision_shape_tb;
 localparam B=8,W=640,H=360;
 reg clk=0;
 always #5 clk=~clk;
 reg reset_n=0,start=0,fs=0,valid=0,ink=0;
 reg [15:0] x=0,y=0;
 wire done,busy;
 wire [2:0] status;
 wire [11:0] length_px,width_px;
 edge_shape_detector #(.WIDTH(W),.HEIGHT(H),.BLOCK(B),.FOREGROUND_MODE(1)) dut(
  .stack_grant(1'b1),.stack_q(16'd0),.clk(clk),.rst_n(reset_n),.start(start),.frame_start(fs),
  .canny_active(1'b1),.edge_valid(valid),.edge_bit(ink),.edge_x(x),.edge_y(y),
  .busy(busy),.done(done),.status(status),.rectangle_length_px(length_px),.rectangle_width_px(width_px));
 task frame_pulse;
 begin fs=1;@(negedge clk);fs=0;end endtask
 integer row,col,u,v;
 task measure(input integer tilt,expected_l,expected_w);
 begin
  start=1;@(negedge clk);start=0;repeat(4000)@(negedge clk);frame_pulse;
  for(row=0;row<45;row=row+1)
   for(col=0;col<80;col=col+1)begin
    x=col*B;y=row*B;valid=1;
    if(tilt==0)ink=col>=20 && col<56 && row>=13 && row<32;
    else begin
     u=15*(col-39)+4*(row-22);v=-4*(col-39)+15*(row-22);
     ink=u>=-270 && u<=270 && v>=-138 && v<=138;
    end
    @(negedge clk);
   end
  valid=0;repeat(20)@(negedge clk);frame_pulse;
  wait(done);@(negedge clk);
  $display("tilt=%d status=%d length=%d width=%d",tilt,status,length_px,width_px);
  if(status!=4 || length_px+8<expected_l || length_px>expected_l+8 || width_px+8<expected_w || width_px>expected_w+8)
   $fatal(1,"unexpected rectangle result");
 end endtask
 initial begin repeat(5)@(negedge clk);reset_n=1;measure(0,288,152);measure(1,278,142);$display("PASS axis-aligned and rotated rectangle fitting");$finish;end
 initial begin #20000000;$fatal(1,"geometry timeout");end
endmodule
