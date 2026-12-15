`include "regional_canny_threshold.v"
`include "smooth_regional_threshold.v"
`include "tile12_threshold.v"
`include "gaussian3_stream.v"
`include "canny_direction_nms.v"
`include "median9.v"
`include "component8_filter.v"
`include "edge_params.vh"

// Streaming Canny edge detector for the demo full-resolution processing raster.
// Pipeline: edge-aware median/central-five smoothing -> Gaussian -> Sobel -> NMS ->
// double threshold -> seven-hop hysteresis + area/span filtering + bounded thinning.
module canny_pipeline #(
    parameter WIDTH = `IMG_WIDTH,
    parameter HEIGHT = `IMG_HEIGHT,
    parameter TH_BITS = `THRESH_BITS,
    parameter EXTERNAL_HISTORY=0,EXTERNAL_FILTER=0,REGIONAL=0,POST_THINNING=1,SMALL_TILES=0
)(
    input wire clk,
    input wire rst_n,
    input wire in_valid,
    input wire [7:0] gray_in,
    input wire [15:0] x_in,
    input wire [15:0] y_in,
    input wire [TH_BITS-1:0] high_thresh,
    output wire sobel_valid,sobel_edge,output wire [15:0] sobel_x,sobel_y,
    output wire edge_out,
    output wire edge_valid,
    output wire [15:0] x_out,
    output wire [15:0] y_out,
    output wire [3:0] hist_re,hist_we,output wire [63:0] hist_ra,hist_wa,
    output wire [81:0] hist_wdata,input wire [81:0] hist_rdata,
    input wire adaptive_enable,split_layout,input wire [31:0] tile_score,input wire tile_ready,output wire [13:0] tile_index,output wire [6:0] tile_row,prefetch_row,
    output wire class_valid,output wire [1:0] candidate_class,
    output wire [15:0] class_x,class_y
);
    wire [7:0] median_pixel;
    wire median_valid;
    wire [15:0] median_x,median_y;
    median9 #(.WIDTH(WIDTH),.EXTERNAL_HISTORY(EXTERNAL_HISTORY),.FLAT_SMOOTH(1)) u_median(.clk(clk),.rst_n(rst_n),
      .in_valid(in_valid),.gray_in(gray_in),.x_in(x_in),.y_in(y_in),
      .pixel(median_pixel),.valid(median_valid),.x_out(median_x),.y_out(median_y),
      .hist_re(hist_re[0]),.hist_we(hist_we[0]),.hist_ra(hist_ra[0+:16]),.hist_wa(hist_wa[0+:16]),
      .hist_wdata(hist_wdata[0+:16]),.hist_rdata(hist_rdata[0+:16]));
    // ------------------------------------------------------------------
    // 1) Gaussian smoothing, kernel [1 2 1; 2 4 2; 1 2 1] / 16.
    // ------------------------------------------------------------------
    wire [7:0] g00,g01,g02,g10,g11,g12,g20,g21,g22;
    wire gwin_valid;
    wire [15:0] gwin_x,gwin_y;
    line_buffer_3x3 #(.DW(8),.WIDTH(WIDTH),.INPUT_BORDER(1),.EXTERNAL_HISTORY(EXTERNAL_HISTORY)) u_gaussian_window(
        .clk(clk),.rst_n(rst_n),.de(median_valid),.din(median_pixel),
        .x_in(median_x),.y_in(median_y),
        .w00(g00),.w01(g01),.w02(g02),
        .w10(g10),.w11(g11),.w12(g12),
        .w20(g20),.w21(g21),.w22(g22),
        .win_valid(gwin_valid),.win_x(gwin_x),.win_y(gwin_y),
        .hist_re(hist_re[1]),.hist_we(hist_we[1]),.hist_ra(hist_ra[16+:16]),.hist_wa(hist_wa[16+:16]),
        .hist_wdata(hist_wdata[16+:16]),.hist_rdata(hist_rdata[16+:16]));

    reg [9:0] gauss_row0,gauss_row1,gauss_row2;
    reg gauss_s1_valid;
    reg [15:0] gauss_s1_x,gauss_s1_y;
    reg [7:0] gauss_pixel;
    reg gauss_valid;
    reg [15:0] gauss_x,gauss_y;
    wire [11:0] gauss_total = {2'b0,gauss_row0} +
                              ({2'b0,gauss_row1} << 1) +
                              {2'b0,gauss_row2};
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            gauss_row0<=0; gauss_row1<=0; gauss_row2<=0;
            gauss_s1_valid<=0; gauss_s1_x<=0; gauss_s1_y<=0;
            gauss_pixel<=0; gauss_valid<=0; gauss_x<=0; gauss_y<=0;
        end else begin
            gauss_row0 <= {2'b0,g00}+({2'b0,g01}<<1)+{2'b0,g02};
            gauss_row1 <= {2'b0,g10}+({2'b0,g11}<<1)+{2'b0,g12};
            gauss_row2 <= {2'b0,g20}+({2'b0,g21}<<1)+{2'b0,g22};
            gauss_s1_valid <= gwin_valid;
            gauss_s1_x <= gwin_x; gauss_s1_y <= gwin_y;
            gauss_pixel <= (gauss_total + 12'd8) >> 4;
            gauss_valid <= gauss_s1_valid;
            gauss_x <= gauss_s1_x; gauss_y <= gauss_s1_y;
        end
    end

    // ------------------------------------------------------------------
    // 2) Sobel gradient and four-bin direction quantisation.
    // ------------------------------------------------------------------
    wire [7:0] smooth_pixel;wire smooth_valid;wire [15:0] smooth_x,smooth_y;
    generate if(REGIONAL)begin: extended_gaussian
     wire [7:0] p;wire v;wire [15:0] xx,yy;
     gaussian3_stream #(.WIDTH(WIDTH),.BORDER(2)) u_second(
      .clk(clk),.rst_n(rst_n),.in_valid(gauss_valid),.pixel(gauss_pixel),.x(gauss_x),.y(gauss_y),
      .valid(v),.out_pixel(p),.out_x(xx),.out_y(yy));
     assign smooth_pixel=adaptive_enable ? p:gauss_pixel;assign smooth_valid=adaptive_enable ? v:gauss_valid;
     assign smooth_x=adaptive_enable ? xx:gauss_x;assign smooth_y=adaptive_enable ? yy:gauss_y;
    end else begin
     assign smooth_pixel=gauss_pixel;assign smooth_valid=gauss_valid;assign smooth_x=gauss_x;assign smooth_y=gauss_y;
    end endgenerate
    wire [7:0] s00,s01,s02,s10,s11,s12,s20,s21,s22;
    wire swin_valid;
    wire [15:0] swin_x,swin_y;
    line_buffer_3x3 #(.DW(8),.WIDTH(WIDTH),.INPUT_BORDER(2),.DYNAMIC_BORDER(REGIONAL),.EXTERNAL_HISTORY(EXTERNAL_HISTORY)) u_sobel_window(
        .clk(clk),.rst_n(rst_n),.de(smooth_valid),.din(smooth_pixel),
        .x_in(smooth_x),.y_in(smooth_y),.extra_guard(adaptive_enable),
        .w00(s00),.w01(s01),.w02(s02),
        .w10(s10),.w11(s11),.w12(s12),
        .w20(s20),.w21(s21),.w22(s22),
        .win_valid(swin_valid),.win_x(swin_x),.win_y(swin_y),
        .hist_re(hist_re[2]),.hist_we(hist_we[2]),.hist_ra(hist_ra[32+:16]),.hist_wa(hist_wa[32+:16]),
        .hist_wdata(hist_wdata[32+:16]),.hist_rdata(hist_rdata[32+:16]));

    reg signed [10:0] dx0,dx1,dx2,dy0,dy1,dy2;
    reg grad_s1_valid;
    reg [15:0] grad_s1_x,grad_s1_y;
    reg signed [10:0] gx,gy;
    reg grad_s2_valid;
    reg [15:0] grad_s2_x,grad_s2_y;
    wire [10:0] gx_abs = gx[10] ? (~gx + 11'd1) : gx;
    wire [10:0] gy_abs = gy[10] ? (~gy + 11'd1) : gy;
    wire [14:0] gx_w={4'b0,gx_abs},gy_w={4'b0,gy_abs};
    wire [14:0] gx_x5=(gx_w<<2)+gx_w,gy_x5=(gy_w<<2)+gy_w;
    wire [14:0] gx_x12=(gx_w<<3)+(gx_w<<2),gy_x12=(gy_w<<3)+(gy_w<<2);
    reg [10:0] magnitude;
    reg [1:0] direction;reg [3:0] direction_weight;
    wire [10:0] major=gx_abs>=gy_abs ? gx_abs:gy_abs,minor=gx_abs>=gy_abs ? gy_abs:gx_abs;
    reg [3:0] ratio_weight;integer ratio;
    always @(*)begin
     ratio_weight=0;
     for(ratio=1;ratio<=8;ratio=ratio+1)if({minor,3'b000}>=major*ratio)ratio_weight=ratio;
    end
    reg grad_valid;
    reg [15:0] grad_x,grad_y;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            dx0<=0;dx1<=0;dx2<=0;dy0<=0;dy1<=0;dy2<=0;
            grad_s1_valid<=0;grad_s1_x<=0;grad_s1_y<=0;
            gx<=0;gy<=0;grad_s2_valid<=0;grad_s2_x<=0;grad_s2_y<=0;
            magnitude<=0;direction<=0;direction_weight<=0;grad_valid<=0;grad_x<=0;grad_y<=0;
        end else begin
            dx0 <= $signed({3'b000,s02})-$signed({3'b000,s00});
            dx1 <= $signed({3'b000,s12})-$signed({3'b000,s10});
            dx2 <= $signed({3'b000,s22})-$signed({3'b000,s20});
            dy0 <= $signed({3'b000,s20})-$signed({3'b000,s00});
            dy1 <= $signed({3'b000,s21})-$signed({3'b000,s01});
            dy2 <= $signed({3'b000,s22})-$signed({3'b000,s02});
            grad_s1_valid <= swin_valid;
            grad_s1_x <= swin_x; grad_s1_y <= swin_y;

            gx <= dx0+(dx1<<<1)+dx2;
            gy <= dy0+(dy1<<<1)+dy2;
            grad_s2_valid <= grad_s1_valid;
            grad_s2_x <= grad_s1_x; grad_s2_y <= grad_s1_y;

            magnitude <= gx_abs+gy_abs;
            direction_weight<=ratio_weight;
            if(REGIONAL && adaptive_enable)direction<={gx_abs<gy_abs,gx[10]!=gy[10]};
            else if(gy_x12 <= gx_x5)
                direction <= 2'd0; // compare left/right
            else if(gx_x12 <= gy_x5)
                direction <= 2'd2; // compare top/bottom
            else if(gx[10] == gy[10])
                direction <= 2'd1; // compare NW/SE
            else
                direction <= 2'd3; // compare NE/SW
            grad_valid <= grad_s2_valid;
            grad_x <= grad_s2_x; grad_y <= grad_s2_y;
        end
    end

    assign sobel_valid=grad_valid;assign sobel_edge=magnitude>=high_thresh;assign sobel_x=grad_x;assign sobel_y=grad_y;
    // ------------------------------------------------------------------
    // 3) Directional non-maximum suppression and double threshold.
    // Class encoding: 0=none, 1=weak, 2=strong.
    // ------------------------------------------------------------------
    localparam MDW=REGIONAL ? 17:13;
    wire [MDW-1:0] md00,md01,md02,md10,md11,md12,md20,md21,md22;
    wire mdwin_valid;
    wire [15:0] mdwin_x,mdwin_y;
    line_buffer_3x3 #(.DW(MDW),.WIDTH(WIDTH),.INPUT_BORDER(3),.DYNAMIC_BORDER(REGIONAL),.EXTERNAL_HISTORY(EXTERNAL_HISTORY)) u_nms_window(
        .clk(clk),.rst_n(rst_n),.de(grad_valid),
        .din(REGIONAL ? {direction,direction_weight,magnitude}:{direction,magnitude}),.extra_guard(adaptive_enable),.x_in(grad_x),.y_in(grad_y),
        .w00(md00),.w01(md01),.w02(md02),
        .w10(md10),.w11(md11),.w12(md12),
        .w20(md20),.w21(md21),.w22(md22),
        .win_valid(mdwin_valid),.win_x(mdwin_x),.win_y(mdwin_y),
        .hist_re(hist_re[3]),.hist_we(hist_we[3]),.hist_ra(hist_ra[48+:16]),.hist_wa(hist_wa[48+:16]),
        .hist_wdata(hist_wdata[48+:2*MDW]),.hist_rdata(hist_rdata[48+:2*MDW]));

    generate if(!REGIONAL)begin assign hist_wdata[81:74]=0;end endgenerate
    reg [10:0] nms_a,nms_b;
    always @(*) begin
        case(md11[12:11])
            2'd0: begin nms_a=md10[10:0]; nms_b=md12[10:0]; end
            2'd1: begin nms_a=md00[10:0]; nms_b=md22[10:0]; end
            2'd2: begin nms_a=md01[10:0]; nms_b=md21[10:0]; end
            default: begin nms_a=md02[10:0]; nms_b=md20[10:0]; end
        endcase
    end
    // Consistent asymmetric tie-break thins a two-sample equal ridge.
    // The split path already ORs adjacent binary samples during decimation.
    wire nms_keep = (md11[10:0] > nms_a) && (md11[10:0] >= nms_b);
    // A half-strength low threshold promotes too much sensor/texture noise.
    // Three quarters still reconnects real contours but rejects most weak
    // responses from blinds, fabric and Bayer residuals.
    wire [TH_BITS-1:0] low_thresh = high_thresh - (high_thresh >> 2);
    reg [1:0] edge_class0;
    reg class0_valid;
    reg [15:0] class0_x,class0_y;
    generate if(REGIONAL)begin: local_threshold
    wire [1:0] cc;wire cv;wire [15:0] cx,cy;
    wire nv,nk;wire [10:0] nm;wire [15:0] nx,ny;
    canny_direction_nms u_direction(.clk(clk),.rst_n(rst_n),.stable_mode(adaptive_enable),.in_valid(mdwin_valid),
     .a(md00),.b(md01),.c(md02),.d(md10),.e(md11),.f(md12),.g(md20),.h(md21),.i(md22),.x(mdwin_x),.y(mdwin_y),
     .valid(nv),.keep(nk),.magnitude(nm),.out_x(nx),.out_y(ny));
    if(SMALL_TILES)begin: tiles12
     tile12_threshold #(.WIDTH(WIDTH),.HEIGHT(HEIGHT)) u_small(
      .clk(clk),.rst_n(rst_n),.enable(adaptive_enable),.split_layout(split_layout),.in_valid(nv),.keep(nk),.magnitude(nm),.base_threshold(high_thresh),.x(nx),.y(ny),
      .tile_score(tile_score),.tile_ready(tile_ready),.tile_index(tile_index),.tile_row(tile_row),.prefetch_row(prefetch_row),.valid(cv),.edge_class(cc),.out_x(cx),.out_y(cy));
    end else begin: tiles80
     wire [9:0] old_tile_index;assign tile_index={4'd0,old_tile_index};assign tile_row=0;assign prefetch_row=0;
    smooth_regional_threshold #(.WIDTH(WIDTH),.HEIGHT(HEIGHT)) u_local(
      .clk(clk),.rst_n(rst_n),.enable(adaptive_enable),.split_layout(split_layout),
      .in_valid(nv),.keep(nk),.magnitude(nm),.base_threshold(high_thresh),.x(nx),.y(ny),
      .tile_score(tile_score[3:0]),.tile_index(old_tile_index),.valid(cv),.edge_class(cc),.out_x(cx),.out_y(cy));
    end
    always @(*)begin edge_class0=cc;class0_valid=cv;class0_x=cx;class0_y=cy;end
    end else begin: fixed_threshold
    assign tile_index=0;assign tile_row=0;assign prefetch_row=0;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            edge_class0<=0;class0_valid<=0;class0_x<=0;class0_y<=0;
        end else begin
            class0_valid <= mdwin_valid;
            class0_x <= mdwin_x; class0_y <= mdwin_y;
            if(!nms_keep)
                edge_class0 <= 2'd0;
            else if(md11[10:0] >= high_thresh)
                edge_class0 <= 2'd2;
            else if(md11[10:0] >= low_thresh)
                edge_class0 <= 2'd1;
            else
                edge_class0 <= 2'd0;
        end
    end

    end endgenerate
    // 4) Seven-hop bounded hysteresis and exact <8-candidate component rejection.
    assign class_valid=class0_valid;assign candidate_class=edge_class0;
    assign class_x=class0_x;assign class_y=class0_y;
    generate if(!EXTERNAL_FILTER)begin: internal_filter
    component8_filter #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.INPUT_BORDER(4),.MIN_COMPONENT_PIXELS(8),.REFINE_CANNY(1),.THIN_CANNY(POST_THINNING)) u_components(
      .clk(clk),.rst_n(rst_n),.in_valid(class0_valid),.edge_class(edge_class0),
      .x_in(class0_x),.y_in(class0_y),.edge_out(edge_out),.edge_valid(edge_valid),
      .x_out(x_out),.y_out(y_out));
    end else begin assign edge_out=0;assign edge_valid=0;assign x_out=0;assign y_out=0;end endgenerate
endmodule
