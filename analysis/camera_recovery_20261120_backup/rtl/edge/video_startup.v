`ifndef VIDEO_STARTUP_V
`define VIDEO_STARTUP_V
// Assert on loss of readiness. Release in the clock domain using the reset.
module video_reset_release(input wire clk,ready,output wire rst_n);
 (* async_reg="true" *) reg [2:0] release_pipe=0;
 always @(posedge clk or negedge ready)
  if(!ready)release_pipe<=0;
  else release_pipe<={release_pipe[1:0],1'b1};
 assign rst_n=release_pipe[2];
endmodule

// Keep a valid HDMI raster during startup. Select the camera after an active
// frame has reached the end of the video pipeline. Use vertical blank for
// each change of source and keep sync and RGB on the same registered path.
module video_startup_mux(
 input wire clk,rst_n,source_valid,
 input wire fallback_hs,fallback_vs,fallback_de,input wire [23:0] fallback_rgb,
 input wire source_hs,source_vs,source_de,input wire [23:0] source_rgb,
 output reg out_hs,out_vs,out_de,output reg [23:0] out_rgb
);
 (* async_reg="true" *) reg [2:0] valid_sync;
 reg source_vs_d,fallback_vs_d,active_seen,use_source;
 wire source_boundary=source_vs && !source_vs_d;
 wire fallback_boundary=fallback_vs && !fallback_vs_d;
 wire select_source=source_boundary && active_seen && valid_sync[2];
 wire select_fallback=fallback_boundary && !valid_sync[2];
 wire source_next=select_source || (use_source && !select_fallback);
 always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
   valid_sync<=0;source_vs_d<=0;fallback_vs_d<=0;active_seen<=0;use_source<=0;
   out_hs<=0;out_vs<=0;out_de<=0;out_rgb<=0;
  end else begin
   valid_sync<={valid_sync[1:0],source_valid};
   source_vs_d<=source_vs;fallback_vs_d<=fallback_vs;
   if(!valid_sync[2] || source_boundary)active_seen<=0;
   else if(source_de)active_seen<=1;
   use_source<=source_next;
   {out_hs,out_vs,out_de,out_rgb}<=source_next ?
    {source_hs,source_vs,source_de,source_rgb}:{fallback_hs,fallback_vs,fallback_de,fallback_rgb};
  end
 end
endmodule
`endif
