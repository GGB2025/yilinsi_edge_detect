`timescale 1ns/1ps
module vision_ocr_tb;
 localparam W=640,H=360;
 reg clk=0;
 always #5 clk=~clk;
 reg rst_n=0,start=0,frame_start=0,valid=0,native_mode=1;
 reg [15:0] x=0,y=0;
 reg [7:0] gray=0;
 reg [7:0] pixels[0:W*H-1],half_pixels[0:W*H/4-1];
 wire ink_valid,ink;
 wire [15:0] ix,iy;
 reg sample_valid=0;
 reg [15:0] sx=0,sy=0;
 reg [15:0] mask_x[0:16383],mask_y[0:16383];
 integer points=0;
 reg [15:0] scratch[0:127],q;
 wire [6:0] ra,wa;
 wire we;
 wire [15:0] data;
 wire active,busy,done;
 wire [3:0] status,count;
 wire [39:0] digits;
 wire [439:0] boxes;
 wire [8:0] best,seek_index;
 wire seek;
 reg [8:0] displayed_index=0;
 always @(posedge clk)begin
  q<=scratch[ra];if(we)scratch[wa]<=data;
  if(seek)displayed_index<=seek_index;
 end
 shape_foreground_pipeline #(.WIDTH(W),.HEIGHT(H),.EXTERNAL_FILTER(1)) foreground(
  .clk(clk),.rst_n(rst_n),.in_valid(valid),.gray_in(gray),.background_level(8'd200),
  .bright_lines(1'b0),.soft_ink(!native_mode),.high_thresh(11'd24),.x_in(x),.y_in(y),
  .class_valid(ink_valid),.class_x(ix),.class_y(iy),.local_ink_bit(ink));
 clip_digit_scanner #(.WIDTH(W),.HEIGHT(H)) scanner(
  .store_q(q),.store_ra(ra),.store_wa(wa),.store_we(we),.store_data(data),
  .clk(clk),.rst_n(rst_n),.start(start),.cancel(1'b0),.frame_start(frame_start),
  .in_valid(sample_valid),.ink(1'b1),.x(sx),.y(sy),.native_mode(native_mode),.native_valid(1'b1),
  .saved_count(9'd2),.display_index(displayed_index),.display_valid(1'b1),
  .recording(1'b0),.seek_ready(1'b1),.frame_quality(displayed_index==0 ? 24'd10:24'd30),
  .active(active),.busy(busy),.done(done),.status(status),.best_count(count),
  .best_digits(digits),.best_boxes(boxes),.seek_valid(seek),.seek_index(seek_index),.best_index(best));
 integer i,j,f,n,t;
 always @(posedge clk)if(ink_valid && ink)begin
  if(native_mode && (iy<32 || iy>320 || ix<69 || ix>615))
   $fatal(1,"false ink in shadowed background at %d,%d",ix,iy);
  mask_x[points]<=ix;mask_y[points]<=iy;points<=points+1;
 end
 always @(posedge clk)if(scanner.rd)
  $display("regions=%d overflow=%d ink=%d",scanner.rc,scanner.ro,points);
 always @(posedge clk)if(scanner.md)
  $display("candidate %d box=%h confidence=%d grid=%h",scanner.mdigit,scanner.box,scanner.confidence,scanner.classify.ink);
 task capture_mask;
 begin
  for(j=0;j<H;j=j+1)begin
   for(i=0;i<W;i=i+1)begin
    x=i;y=j;valid=1;
    if(native_mode)gray=pixels[j*W+i];
    else if(i<W/4 || i>=3*W/4 || j<H/4 || j>=3*H/4)gray=210;
    else gray=half_pixels[(j-H/4)*(W/2)+(i-W/4)];
    @(negedge clk);
   end
   valid=0;repeat(64)@(negedge clk);
  end
  if(points<2000)$fatal(1,"foreground missing");
 end endtask
 task send_frame;
 begin
  @(negedge clk);frame_start=1;
  @(negedge clk);frame_start=0;
  repeat(150)@(negedge clk);
  if(native_mode || displayed_index!=0)begin
   for(t=0;t<points;t=t+1)begin
    if(t!=0 && mask_y[t]!=mask_y[t-1])begin
     sample_valid=0;repeat(160)@(negedge clk);
    end
    sx=mask_x[t];sy=mask_y[t];sample_valid=1;
    @(negedge clk);
   end
  end
  sample_valid=0;repeat(150)@(negedge clk);
 end endtask
 task run(input integer max_frames);
 begin
  rst_n=0;start=0;valid=0;frame_start=0;points=0;
  repeat(4)@(negedge clk);rst_n=1;
  capture_mask;
  start=1;@(negedge clk);start=0;
  for(f=0;f<max_frames && busy;f=f+1)send_frame;
  $display("native=%d status=%d count=%d result=%h best=%d boxes=%h",native_mode,status,count,digits,best,boxes);
  if(status!=2 || count!=10 || digits!=40'h9876543210 || best!=(native_mode ? 0:1))
   $fatal(1,"OCR result mismatch");
  for(n=0;n<10;n=n+1)begin
   if(boxes[n*44+:11] > ((70+(n%5)*110)/(native_mode ? 1:2))+15 ||
      boxes[n*44+:11]+3 < (70+(n%5)*110)/(native_mode ? 1:2))
    $fatal(1,"box X mismatch for digit %d",n);
  end
 end endtask
 initial begin
  $readmemh("../vision_native.mem",pixels);
  $readmemh("../vision_half.mem",half_pixels);
  run(27);
  native_mode=0;run(36);
  $display("PASS photo-derived digit fixtures, grayscale shadow suppression, replay selection and boxes");
  $finish;
 end
endmodule
