`include "clip_digit_scanner.v"
`include "ocr_clip_bridge.v"
`include "digit_frame_quality.v"
`include "rtl/frame_buffer/clip_status_cdc.v"
`include "rtl/shape/shape_box_overlay.v"
`include "rtl/shape/shape_recognition_cdc.v"
`include "rtl/frame_buffer/replay_command_cdc.v"

/////////////////////////////////////////////////////////////////////////////
//
// Copyright (C) 2013-2021 Efinix Inc. All rights reserved.
//
// Description:
// Example top file for ti60f225 dev kit OOB design
//
// Language:  Verilog 2001
//
// ------------------------------------------------------------------------------

/////////////////////////////////////////////////////////////////////////////////
//`define SOFT_TAP 1
`include "ddr3_controller/ddr3_parameter.vh"
// Keep the v3.5 panel wrapper in the durable source graph.  Efinity 2025.1
// rewrites the project XML after a build and removes manually added entries.
`include "dsi_tx/dsi_tx_top.v"
// `include "define.v"

module ti60f225_oob_top #(

	parameter                       RANK_RATIO         = 1,       // # of unique CS outputs per rank
	parameter                       ASYN_AXI_CLK       = `ASYN_AXI_CLK, 
	parameter                       RANKS              = `RANKS,
	parameter                       CK_WIDTH           = `CK_WIDTH,       // # of CK/CK# outputs to memory   
	parameter                       CKE_WIDTH          = `CKE_WIDTH,       // # of cke outputs
	parameter                       CS_WIDTH           = `CS_WIDTH,       // # of unique CS outputs
	parameter                       BANK_WIDTH         = `BANK_WIDTH,       // # of bank bits
	parameter                       ROW_WIDTH          = `ROW_WIDTH,       // DRAM address bus width
	parameter                       COL_WIDTH          = `COL_WIDTH,      // column address width
	parameter                       DM_WIDTH           = `DM_WIDTH,       // # of DM (data mask)
	parameter                       DQS_WIDTH          = `DQS_WIDTH,       // # of DQS (strobe)
	parameter                       DQ_WIDTH           = `DQ_WIDTH,      // # of DQ (data)
	parameter                       ODT_WIDTH          = `ODT_WIDTH,
	parameter                       DQ_CNT_WIDTH       = `DQ_CNT_WIDTH,       // = ceil(log2(DQ_WIDTH))
	parameter                       DQS_CNT_WIDTH      = `DQS_CNT_WIDTH,       // = ceil(log2(DQS_WIDTH))  
	parameter                       DRAM_WIDTH         = `DRAM_WIDTH,       // # of DQ per DQS   
	parameter                       DATA_WIDTH         = `DATA_WIDTH,
	parameter                       ADDR_WIDTH         = `ADDR_WIDTH,    
	parameter                       AXI_ID_WIDTH       = `AXI_ID_WIDTH,
	parameter                       AXI_ADDR_WIDTH     = `AXI_ADDR_WIDTH,
	parameter                       AXI_DATA_WIDTH     = `AXI_DATA_WIDTH
)
(
   //Clocks 
	input	wire	i_arstn, // SW2/P13: active-low menu cursor down, legacy name
    input wire key_dec_n, // SW3/N13: active-low menu confirm
    input	wire	i_mipi_rx_pclk,
    input wire  vid_clk_dvi2,
    input wire hdmi_tx_slow_clk,
    // input   wire    i_soc_clk,
    input wire CLK_5M,
    input  wire CLK_25M,
	output  wire    pll_inst1_RSTN,
	input	wire	i_pll_locked,
	input 	wire  	pll_locked,
	output  wire    pll_inst4_RSTN,
	input   wire    pll_inst4_LOCKED,
	output  wire  	USER_PLL_RSTN,
    output 	wire 	DDR3_PLL_RSTN,
	input 	wire  	user_pll_locked,
    //CSI Interface
    input	 wire		io_cam_sda_IN,
    output wire   io_cam_sda_OUT,
    output wire		io_cam_sda_OE,

    output io_cam_scl_OUT,
    input io_cam_scl_IN,
    output io_cam_scl_OE,

    output	wire		o_cam_rst_p,
    
    input	wire		i_cam_ck_LP_P_IN,
    input	wire		i_cam_ck_LP_N_IN,
    output	wire		o_cam_ck_HS_TERM,
    output	wire		o_cam_ck_HS_ENA,
    input	wire		i_cam_ck_CLKOUT,
    
    input	wire	[7:0]			cam_d0_HS_IN,
    input	  wire		      cam_d0_LP_P_IN,
    input	  wire		      cam_d0_LP_N_IN,
    output	wire		      cam_d0_HS_TERM,
    output	wire		      cam_d0_HS_ENA,
    output	wire		      cam_d0_RST,
    output	wire		      cam_d0_FIFO_RD,
    input	  wire		      cam_d0_FIFO_EMPTY,
    
    input 	wire	[7:0]			cam_d1_HS_IN,
    input	  wire		        cam_d1_LP_P_IN,
    input	  wire		        cam_d1_LP_N_IN,
    output	wire		        cam_d1_HS_TERM,
    output	wire		        cam_d1_HS_ENA,
    output	wire		        cam_d1_RST,
    output	wire		        cam_d1_FIFO_RD,
    input	  wire		        cam_d1_FIFO_EMPTY,
    
    input 	wire	[7:0]			cam_d2_HS_IN,
    input	  wire		        cam_d2_LP_P_IN,
    input	  wire		        cam_d2_LP_N_IN,
    output	wire		        cam_d2_HS_TERM,
    output	wire		        cam_d2_HS_ENA,
    output	wire		        cam_d2_RST,
    output	wire		        cam_d2_FIFO_RD,
    input	  wire		        cam_d2_FIFO_EMPTY,  
   
    input 	wire	[7:0]			cam_d3_HS_IN,
    input	  wire		        cam_d3_LP_P_IN,
    input	  wire		        cam_d3_LP_N_IN,
    output	wire		        cam_d3_HS_TERM,
    output	wire		        cam_d3_HS_ENA,
    output	wire		        cam_d3_RST,
    output	wire		        cam_d3_FIFO_RD,
    input	  wire		        cam_d3_FIFO_EMPTY,

	
	input 					tx_cal_clk_90edge,
  	input 					rx_cal_clk,
  	input 					tx_cal_clk,
	input                              core_clk,     // CORE CLK @ 100MHz
	input                              sdram_clk,    // SDRAM CK @ 400MHz
	// PLL status flags  
	output [2:0]                       pll_shift,  
	output [4:0]                       pll_shift_sel,
	output                             pll_shift_ena,  
	// memory interface ports
	output                             ddr_ck_hi,
	output                             ddr_ck_lo,
	output                             ddr_reset_n,
	output [CKE_WIDTH-1:0]             ddr_cke,     
	output [ROW_WIDTH-1:0]             ddr_addr,
	output [BANK_WIDTH-1:0]            ddr_ba,
	output                             ddr_cas_n,
 
	output [CS_WIDTH*RANK_RATIO-1:0]   ddr_cs_n,
	output                             ddr_ras_n,
	output                             ddr_we_n,
	
	input  [DQS_WIDTH-1:0]             ddr_dqs_in_hi,
	input  [DQS_WIDTH-1:0]             ddr_dqs_in_lo,
	input  [DQ_WIDTH-1:0]              ddr_dq_in_hi,
	input  [DQ_WIDTH-1:0]              ddr_dq_in_lo,
	
	output [DQS_WIDTH-1:0]             ddr_dqs_oe,
	output [DQS_WIDTH-1:0]             ddr_dqs_oe_n,
	output [DQ_WIDTH-1:0]              ddr_dq_oe,  
	output [DQS_WIDTH-1:0]             ddr_dqs_out_hi,
	output [DQS_WIDTH-1:0]             ddr_dqs_out_lo,
	output [DQ_WIDTH-1:0]              ddr_dq_out_hi,
	output [DQ_WIDTH-1:0]              ddr_dq_out_lo,
	output [DM_WIDTH-1:0]              ddr_dm_hi,
	output [DM_WIDTH-1:0]              ddr_dm_lo,
	output [ODT_WIDTH-1:0]             ddr_odt,

       //LED
       output [3:0] led,

       // MIPI DSI
       input	wire	                     i_mipi_tx_pclk		,
       output	wire	                     mipi_dp_clk_LP_P_OUT		,
       output	wire	                     mipi_dp_clk_LP_N_OUT		,
       output	wire	[7:0] 	              mipi_dp_clk_HS_OUT		,
       output	wire	                     mipi_dp_clk_HS_OE		,
       output	wire	                     mipi_dp_data3_LP_P_OUT	,
       output	wire	                     mipi_dp_data2_LP_P_OUT	,
       output	wire	                     mipi_dp_data1_LP_P_OUT	,
       output	wire	                     mipi_dp_data0_LP_P_OUT	,
       output	wire	                     mipi_dp_data3_LP_N_OUT	,
       output	wire	                     mipi_dp_data2_LP_N_OUT	,
       output	wire	                     mipi_dp_data1_LP_N_OUT	,
       output	wire	                     mipi_dp_data0_LP_N_OUT	,
       output	wire	[7:0] 	              mipi_dp_data0_HS_OUT	       ,
       output	wire	[7:0] 	              mipi_dp_data1_HS_OUT	       ,
       output	wire	[7:0] 	              mipi_dp_data2_HS_OUT	       ,
       output	wire	[7:0] 	              mipi_dp_data3_HS_OUT	       ,
       output	wire	                     mipi_dp_data3_HS_OE		,
       output	wire	                     mipi_dp_data2_HS_OE		,
       output	wire	                     mipi_dp_data1_HS_OE		,
       output	wire	                     mipi_dp_data0_HS_OE		,

       output	wire	                     mipi_dp_clk_RST		,
       output	wire	                     mipi_dp_data0_RST		,
       output	wire	                     mipi_dp_data1_RST		,
       output	wire	                     mipi_dp_data2_RST		,
       output	wire	                     mipi_dp_data3_RST		,
       output	wire	                     mipi_dp_clk_LP_P_OE		,
       output	wire	                     mipi_dp_clk_LP_N_OE		,
       output	wire	                     mipi_dp_data3_LP_P_OE	,
       output	wire	                     mipi_dp_data3_LP_N_OE	,
       output	wire	                     mipi_dp_data2_LP_P_OE	,
       output	wire	                     mipi_dp_data2_LP_N_OE	,
       output	wire	                     mipi_dp_data1_LP_P_OE	,
       output	wire	                     mipi_dp_data1_LP_N_OE	,
       output	wire	                     mipi_dp_data0_LP_P_OE	,
       output	wire	                     mipi_dp_data0_LP_N_OE	,

       input  wire	                     mipi_dp_data0_LP_P_IN	,
       input  wire	                     mipi_dp_data0_LP_N_IN	,
       output	wire	                     LCD_RST_P			,
       output wire                        LCD_POWER			,

       // hdmi interface

    output tmds_tx_clk_TX_OE,
    output [9:0] tmds_tx_clk_TX_DATA,
    output tmds_tx_clk_TX_RST,
    output tmds_tx_data0_TX_OE,
    output [9:0] tmds_tx_data0_TX_DATA,
    output tmds_tx_data0_TX_RST,
    output tmds_tx_data1_TX_OE,
    output [9:0] tmds_tx_data1_TX_DATA,
    output tmds_tx_data1_TX_RST,
    output tmds_tx_data2_TX_OE,
    output [9:0] tmds_tx_data2_TX_DATA,
    output tmds_tx_data2_TX_RST


);

function integer log2;
	input	integer	val;
	integer	i;
	begin
		log2 = 0;
		for (i=0; 2**i<val; i=i+1)
			log2 = i+1;
	end
endfunction


//===============================================================================
//localparam
//===============================================================================
localparam WR_FIFO_DEPTH  = 1024;
localparam RD_FIFO_DEPTH  = 1024;

localparam	MAX_HRES		= 12'd1920;
localparam	MAX_VRES		= 12'd1080;
localparam	HSP			= 8'd2;
localparam	HBP			= 8'd88;
localparam	HFP			= 8'd120;
localparam	VSP			= 8'd2;
localparam	VBP			= 8'd20;
localparam	VFP			= 8'd20;
//===============================================================================
//signal
//===============================================================================
   
wire                              app_sr_active;
wire                              app_ref_ack;
wire                              app_zq_ack;
wire                              cal_done;

// Slave Interface Write Address Ports
wire [AXI_ID_WIDTH-1:0]           s_axi_awid;
wire [AXI_ADDR_WIDTH-1:0]         s_axi_awaddr;
wire [7:0]                        s_axi_awlen;
wire [2:0]                        s_axi_awsize;
wire [1:0]                        s_axi_awburst;
wire [0:0]                        s_axi_awlock;
wire [3:0]                        s_axi_awcache;
wire [2:0]                        s_axi_awprot;
wire                              s_axi_awvalid;
wire                              s_axi_awready;
// Slave Interface Write Data Ports
wire [AXI_DATA_WIDTH-1:0]         s_axi_wdata;
wire [(AXI_DATA_WIDTH/8)-1:0]     s_axi_wstrb;
wire                              s_axi_wlast;
wire                              s_axi_wvalid;
wire                              s_axi_wready;
// Slave Interface Write Response Ports
wire                              s_axi_bready;
wire [AXI_ID_WIDTH-1:0]           s_axi_bid;
wire [1:0]                        s_axi_bresp;
wire                              s_axi_bvalid;
// Slave Interface Read Address Ports
wire [AXI_ID_WIDTH-1:0]           s_axi_arid;
wire [AXI_ADDR_WIDTH-1:0]         s_axi_araddr;
wire [7:0]                        s_axi_arlen;
wire [2:0]                        s_axi_arsize;
wire [1:0]                        s_axi_arburst;
wire [0:0]                        s_axi_arlock;
wire [3:0]                        s_axi_arcache;
wire [2:0]                        s_axi_arprot;
wire                              s_axi_arvalid;
wire                              s_axi_arready;
// Slave Interface Read Data Ports
wire                              s_axi_rready;
wire [AXI_ID_WIDTH-1:0]           s_axi_rid;
wire [AXI_DATA_WIDTH-1:0]         s_axi_rdata;
wire [1:0]                        s_axi_rresp;
wire                              s_axi_rlast;
wire                              s_axi_rvalid;




////////////////////////////////////////////////////////////////
// System & Debugger
wire    w_arstn;
wire i_soc_clk;
wire vid_rst_n;
wire mipi_dsi_tx_pll_RSTN;
wire	w_sysclk_mcu_arstn;
wire	w_sysclk_mcu_arst;
wire	w_mipi_rx_pclk_arstn;
wire	w_mipi_rx_pclk_arst;

wire		       w_mipi_rx_vs;
wire		       w_mipi_rx_hs;
wire	       w_mipi_rx_de;
wire	[63:0]			w_mipi_rx_data	;

wire					io_systemReset;



//===================================================================================================
//reset module
//===================================================================================================

reg [15:0] power_on_count = 16'd0;
always @(posedge CLK_5M)
    if (!power_on_count[15]) power_on_count <= power_on_count + 1'b1;
wire power_on_rst_n = power_on_count[15];

assign w_arstn  		       = power_on_rst_n & i_pll_locked & pll_locked & user_pll_locked;
assign pll_inst1_RSTN  		= power_on_rst_n;
assign USER_PLL_RSTN      		= power_on_rst_n;
assign mipi_dsi_tx_pll_RSTN 	= power_on_rst_n;
assign DDR3_PLL_RSTN 		= power_on_rst_n;
reset_ctrl
#(
	.NUM_RST		(2),
	.CYCLE			(1),
	.IN_RST_ACTIVE	(4'b00),
	.OUT_RST_ACTIVE	(4'b10)
)
inst_reset_ctrl
(
	.i_arst		({2{w_arstn}}),//({{4{i_pll_locked}},                  {2{power_on_rst_n}}}),
	.i_clk			({2{i_mipi_rx_pclk}}),
	.o_srst		({w_mipi_rx_pclk_arst, w_mipi_rx_pclk_arstn})
);


reset_ctrl
#(
	.NUM_RST		(2),
	.CYCLE			(10),
	.IN_RST_ACTIVE	(2'b00),
	.OUT_RST_ACTIVE	(2'b10)
)
inst_reset_mcu_ctrl
(
	.i_arst		({2{w_arstn}}),
	.i_clk			({2{i_soc_clk}}),
	.o_srst		({w_sysclk_mcu_arst,w_sysclk_mcu_arstn})
);



reg [25:0] cnt = 'd0;
always @( posedge core_clk)
begin 
       cnt <= cnt + 1'b1;
end
// LED diagnostics are assigned below.

//========================================================================================================
//MIPI RX
//========================================================================================================
wire i_mipi_clk ;
assign i_mipi_clk = core_clk;
assign i_soc_clk  = core_clk;

		assign	cam_d0_RST		= 1'b0;
		assign	cam_d1_RST		= 1'b0;
		assign  cam_d2_RST = 1'b0;
    assign  cam_d3_RST = 1'b0;
	
	
		

		csi_rx_controller inst_efx_csi2_rx
		(
              .reset_n			(power_on_rst_n),
              .clk				(i_mipi_clk),
              .reset_byte_HS_n	(power_on_rst_n),
              .clk_byte_HS		  (i_cam_ck_CLKOUT),
              .reset_pixel_n		(w_mipi_rx_pclk_arstn),
              .clk_pixel			  (i_mipi_rx_pclk),
              
              .Rx_LP_CLK_P		  (i_cam_ck_LP_P_IN),
              .Rx_LP_CLK_N		  (i_cam_ck_LP_N_IN),
              .Rx_HS_enable_C		(o_cam_ck_HS_ENA),
              .LVDS_termen_C		(o_cam_ck_HS_TERM),
              
              .Rx_LP_D_P			({cam_d3_LP_P_IN, cam_d2_LP_P_IN, cam_d1_LP_P_IN, cam_d0_LP_P_IN}),//(r_mipi_rx_data_LP_P_IN_2P),
              .Rx_LP_D_N			({cam_d3_LP_N_IN, cam_d2_LP_N_IN, cam_d1_LP_N_IN, cam_d0_LP_N_IN}),//(r_mipi_rx_data_LP_N_IN_2P),
              .Rx_HS_D_0			(cam_d0_HS_IN),//(r_mipi_rx_data_HS_IN_2P[0*8+:8]),
              .Rx_HS_D_1			(cam_d1_HS_IN),//(r_mipi_rx_data_HS_IN_2P[1*8+:8]),
              .Rx_HS_D_2			(cam_d2_HS_IN),
              .Rx_HS_D_3			(cam_d3_HS_IN),
              .Rx_HS_D_4			(),
              .Rx_HS_D_5			(),
              .Rx_HS_D_6			(),
              .Rx_HS_D_7			(),
              .Rx_HS_enable_D		({cam_d3_HS_ENA    ,cam_d2_HS_ENA    ,cam_d1_HS_ENA    ,cam_d0_HS_ENA    }),//( w_cam_d_HS_ENA),
              .LVDS_termen_D		({cam_d3_HS_TERM   ,cam_d2_HS_TERM   ,cam_d1_HS_TERM   ,cam_d0_HS_TERM   }),
              .fifo_rd_enable		({cam_d3_FIFO_RD   ,cam_d2_FIFO_RD   ,cam_d1_FIFO_RD   ,cam_d0_FIFO_RD   }),
              .fifo_rd_empty		({cam_d3_FIFO_EMPTY,cam_d2_FIFO_EMPTY,cam_d1_FIFO_EMPTY,cam_d0_FIFO_EMPTY}),
              .DLY_enable_D		       (),
              .DLY_inc_D			(),
              .u_dly_enable_D		(),
              .u_dly_inc_D		       (),
              
              .axi_clk			(1'b0),
              .axi_reset_n		       (1'b0),
              .axi_awaddr			(6'b0),
              .axi_awvalid		       (1'b0),
              .axi_awready		       (),
              .axi_wdata			(32'b0),
              .axi_wvalid			(1'b0),
              .axi_wready			(),
              
              .axi_bvalid			(),
              .axi_bready			(1'b0),
              .axi_araddr			(6'b0),
              .axi_arvalid		       (1'b0),
              .axi_arready		       (),
              .axi_rdata			(),
              .axi_rvalid			(),
              .axi_rready			(1'b1),
              
              .hsync_vc0			(w_mipi_rx_hs),
              .hsync_vc1			(),
              .hsync_vc2			(),
              .hsync_vc3			(),
              .vsync_vc0			(w_mipi_rx_vs),
              .vsync_vc1			(),
              .vsync_vc2			(),
              .vsync_vc3			(),
              .vc				(),
              .word_count			(),
              .shortpkt_data_field        (),
              .datatype			(),
              .pixel_per_clk		(),
              .pixel_data			(w_mipi_rx_data),
              .pixel_data_valid	       (w_mipi_rx_de),
              .irq				()
		);

    wire		       w1_mipi_rx_vs;
wire		       w1_mipi_rx_hs;
wire	       w1_mipi_rx_de;
wire	[39:0]			w1_mipi_rx_data	;
sensor_clipper  sensor_clipper_inst (
    .clk(i_mipi_rx_pclk),
    .i_vs(w_mipi_rx_vs),
    .i_hs(w_mipi_rx_hs),
    .i_de(w_mipi_rx_de),
    .i_dat(w_mipi_rx_data[39:0]),

    .o_hs(w1_mipi_rx_hs),
    .o_vs(w1_mipi_rx_vs),
    .o_de(w1_mipi_rx_de),
    .o_dat(w1_mipi_rx_data)
   
  );

//========================================================================================================
//
//========================================================================================================
		

//*************** imx219 config********************/
// mipi_config_imx219_top u_config_imx219(
// 										.i_sys_clk(CLK_5M)    	,    /////48M 
// 										.sys_rstn(vid_rst_n )    ,
// 										.o_sen_rst_n(o_cam_rstn)  	,
										
										// .o_iic_sda_OE(io_cam_sda_OE) ,
										// .i_iic_sda(io_cam_sda_IN)   	,
										// .o_iic_sda(io_cam_sda_OUT)   	,
										// .o_iic_scl(io_cam_scl)    	
										// ); 	

wire scl_padoen_o;
wire sda_padoen_o;


reg [12:0] i2c_rst_cnt = '0;

always @( posedge CLK_5M or negedge w_arstn )
begin
    if( !w_arstn )
       i2c_rst_cnt <= 'd0;
    else 
       i2c_rst_cnt <= i2c_rst_cnt[12] ? i2c_rst_cnt : i2c_rst_cnt + 1'b1;
end
wire i2c_rst_n = i2c_rst_cnt[12];

i2c_master_ctrl_top u2_i2c_master_ctrl_top(
  /*i*/.clk			(CLK_5M		),
  /*i*/.rst_n			(i2c_rst_n		),
  /*i*/.scl_pad_i     (io_cam_scl_IN),//(1'b1),
  /*o*/.scl_pad_o     (io_cam_scl_OUT),
  /*o*/.scl_padoen_o  (scl_padoen_o),
  /*i*/.sda_pad_i     (io_cam_sda_IN),
  /*o*/.sda_pad_o     (io_cam_sda_OUT),
  /*o*/.sda_padoen_o  (sda_padoen_o)
  
  );
assign o_cam_rst_p = ~w_arstn;
assign io_cam_scl_OE = ~scl_padoen_o;
assign io_cam_sda_OE = ~sda_padoen_o;

//=====================================================================================
//frame buffer
//=====================================================================================
wire [7:0] 	ch0_r;
wire [7:0]    ch0_g;
wire [7:0]    ch0_b;
wire ch0_vs;
wire ch0_hs;
wire ch0_de;
// DDR snapshot commands cross from the independent MIPI menu clock.
wire core_digit_seek,core_digit_valid;wire [8:0] core_digit_index,core_digit_seek_index;
wire replay_command_valid;wire [27:0] clip_status_axi,clip_status_menu;
wire [1:0] menu_playback_speed;wire menu_playback_reverse;wire [2:0] playback_options_axi;
wire [3:0] replay_command_id,replay_count_axi,replay_status_axi;
wire [2:0] replay_selected_axi;
wire [1:0] replay_mode_axi;
wire [13:0] edge_tile_index;wire [31:0] edge_tile_score;wire edge_tile_ready;wire [6:0] edge_tile_row,edge_prefetch_row;wire read_split_layout;
wire [1:0] menu_recognition_mode;
reg [1:0] menu_hdmi_mode;
wire read_motion_layout,read_hold_layout;
wire [1:0] effective_hdmi_mode=(menu_recognition_mode==1 || menu_recognition_mode==2) ? 2'd2:menu_hdmi_mode;
wire display_fifo_underflow;
reg display_fifo_fault;
always @(posedge vid_clk_dvi2 or negedge vid_rst_n)
 if(!vid_rst_n)display_fifo_fault<=1'b0;
 else if(display_fifo_underflow)display_fifo_fault<=1'b1;
  frame_buffer #(
.ASPECT_SUPPORT(1),.VIDEO_SUPPORT(1),.SMALL_TILES(1),.DIGIT_SUPPORT(1),
.I_VID_WIDTH         (32),
.O_VID_WIDTH         (16),
.START_ADDR          (32'h00000        ),
.AXI_DATA_WIDTH      ( AXI_DATA_WIDTH	),
.AXI_ADDR_WIDTH      ( AXI_ADDR_WIDTH	),
.WR_FIFO_DEPTH	      ( 1024		),    
.RD_FIFO_DEPTH 	      ( 1024 	),
.BURST_LEN  	       (127),
.FB_NUM	            (3),
.MAX_VID_WIDTH	    (960) ,
.MAX_VID_HIGHT	    (1080) 


)checker0(
 .playback_options(playback_options_axi),.split_view(effective_hdmi_mode==2),.motion_enable(menu_recognition_mode==1),.hold_enable(menu_recognition_mode==2),.hold_refresh(menu_ocr_toggle),.read_motion_layout(read_motion_layout),.read_hold_layout(read_hold_layout),
 .query_clk(hdmi_tx_slow_clk),.query_tile(edge_tile_index),.query_row(edge_tile_row),.prefetch_row(edge_prefetch_row),.tile_score(edge_tile_score),.tile_ready(edge_tile_ready),.read_split_layout(read_split_layout),
       .axi_clk		(core_clk 	        ),
       .rst_n			(vid_rst_n   ),

/*i*/.i_clk			(i_mipi_rx_pclk      ),
/*i*/.i_vs			(w_mipi_rx_vs	),
/*i*/.i_de			(w_mipi_rx_de & w_mipi_rx_hs	),
/*i*/.vin 			({w_mipi_rx_data[39:32],w_mipi_rx_data[29:22],w_mipi_rx_data[19:12],w_mipi_rx_data[9:2]}	),
                     
/*i*/.o_clk			(vid_clk_dvi2),//(i_mipi_rx_pclk	),
/*i*/.o_hs    		(ch0_hs		),			
/*i*/.o_vs    		(ch0_vs		),			
/*i*/.o_de    		(ch0_de		),			
     .display_underflow(display_fifo_underflow),
/*i*/.vout    		({ch0_g,ch0_b}	),//ch0_r,

/*i*/.H_FRONT_PORCH (HFP/2  		),//
/*i*/.H_SYNC 	 	    (HSP	 	),///2
/*i*/.H_VALID 	 	  (MAX_HRES/2     ),//		
/*i*/.H_BACK_PORCH	(HBP/2		),//		
/*i*/.V_FRONT_PORCH (VFP  		),//		
/*i*/.V_SYNC 	 	    (VSP 	 	),//		
/*i*/.V_VALID 	 	  (MAX_VRES     ),//		
/*i*/.V_BACK_PORCH	(VBP		),//		

       .awid			(s_axi_awid	),      
       .awaddr		(s_axi_awaddr	),
       .awlen			(s_axi_awlen	),
       .awsize		(s_axi_awsize	),
       .awburst		(s_axi_awburst),
       .awprot    (s_axi_awprot ),
       .awcache   (s_axi_awcache),
       .awlock		(s_axi_awlock	),
       .awvalid		(s_axi_awvalid),
       .awready		(s_axi_awready),

       .arid			(s_axi_arid	  ),
       .araddr		(s_axi_araddr	),
       .arlen			(s_axi_arlen	),
       .arsize		(s_axi_arsize	),
       .arburst 	(s_axi_arburst),

       .arprot    (s_axi_arprot ),
       .arcache   (s_axi_arcache),
       .arlock 		(s_axi_arlock	),
       .arvalid		(s_axi_arvalid),
       .arready		(s_axi_arready),

       .wdata			(s_axi_wdata	),
       .wstrb			(s_axi_wstrb	),
       .wlast			(s_axi_wlast	),
       .wvalid		(s_axi_wvalid	),
       .wready		(s_axi_wready	),


       .rid			  (s_axi_rid	),
       .rdata			(s_axi_rdata	),
       .rlast			(s_axi_rlast	),
       .rvalid 		(s_axi_rvalid	),
       .rready		(s_axi_rready	),
       .rresp			(s_axi_rresp	),

       .bid			  (s_axi_bid	),
       .bvalid		(s_axi_bvalid	),
       .bready	  (s_axi_bready	),
       .bresp(s_axi_bresp),.digit_seek_valid(core_digit_seek),.digit_seek_index(core_digit_seek_index),.digit_display_valid(core_digit_valid),.digit_display_index(core_digit_index),.replay_command_valid(replay_command_valid),
       .replay_command_id(replay_command_id),.replay_mode(replay_mode_axi),
       .replay_count(replay_count_axi),.replay_status(replay_status_axi),
       .replay_selected(replay_selected_axi),.clip_status_bus(clip_status_axi)
);


ddr3_top                 u_ddr3_top
(

.axi_clk                (core_clk            ),
.core_clk               (core_clk            ),
.sdram_clk              (sdram_clk           ),  
.rx_cal_clk             (rx_cal_clk          ),
.tx_cal_clk             (tx_cal_clk          ),
.tx_cal_clk_90edge      (tx_cal_clk_90edge   ),
.rstn                   (w_arstn             ),      
.pll_shift              (pll_shift           ),
.pll_shift_sel          (pll_shift_sel       ),
.pll_shift_ena          (pll_shift_ena       ),       
///////////////DDR BUS
.ddr_ck_hi              (ddr_ck_hi           ),
.ddr_ck_lo              (ddr_ck_lo           ),
.ddr_cke                (ddr_cke             ),    
.ddr_reset_n            (ddr_reset_n         ),
.ddr_cs_n               (ddr_cs_n            ),
.ddr_ras_n              (ddr_ras_n           ),
.ddr_cas_n              (ddr_cas_n           ),
.ddr_we_n               (ddr_we_n            ),     
.ddr_addr               (ddr_addr            ),
.ddr_ba                 (ddr_ba              ),

.ddr_dqs_oe             (ddr_dqs_oe          ),
.ddr_dqs_oe_n           (ddr_dqs_oe_n        ),
.ddr_dq_oe              (ddr_dq_oe           ),
.ddr_dqs_in_hi          (ddr_dqs_in_hi       ),
.ddr_dqs_in_lo          (ddr_dqs_in_lo       ),
.ddr_dq_in_hi           (ddr_dq_in_hi        ),
.ddr_dq_in_lo           (ddr_dq_in_lo        ),

.ddr_dqs_out_hi         (ddr_dqs_out_hi      ),
.ddr_dqs_out_lo         (ddr_dqs_out_lo      ),
.ddr_dq_out_hi          (ddr_dq_out_hi       ),
.ddr_dq_out_lo          (ddr_dq_out_lo       ),

.ddr_dm_hi              (ddr_dm_hi           ),
.ddr_dm_lo              (ddr_dm_lo           ),
.ddr_odt                (ddr_odt             ),

// Application interface ports
.app_sr_req                     (1'b0),
.app_ref_req                    (1'b0),
.app_zq_req                     (1'b0),
.app_sr_active                  (app_sr_active),
.app_ref_ack                    (app_ref_ack),
.app_zq_ack                     (app_zq_ack),

// Slave Interface Write Address Ports
.s_axi_awid                     (s_axi_awid        ),
.s_axi_awaddr                   (s_axi_awaddr      ),
.s_axi_awlen                    (s_axi_awlen       ),
.s_axi_awsize                   (s_axi_awsize      ),
.s_axi_awburst                  (s_axi_awburst     ),
.s_axi_awlock                   (s_axi_awlock      ),
.s_axi_awcache                  (s_axi_awcache     ),
.s_axi_awprot                   (s_axi_awprot      ),
.s_axi_awqos                    (4'h0              ),
.s_axi_awvalid                  (s_axi_awvalid     ),
.s_axi_awready                  (s_axi_awready     ),
// Slave Interface Write Data Ports
.s_axi_wdata                    (s_axi_wdata       ),
.s_axi_wstrb                    (s_axi_wstrb       ),
.s_axi_wlast                    (s_axi_wlast       ),
.s_axi_wvalid                   (s_axi_wvalid      ),
.s_axi_wready                   (s_axi_wready      ),
// Slave Interface Write Response Ports
.s_axi_bid                      (s_axi_bid         ),
.s_axi_bresp                    (s_axi_bresp       ),
.s_axi_bvalid                   (s_axi_bvalid      ),
.s_axi_bready                   (s_axi_bready      ),
// Slave Interface Read Address Ports
.s_axi_arid                     (s_axi_arid        ),
.s_axi_araddr                   (s_axi_araddr      ),
.s_axi_arlen                    (s_axi_arlen       ),
.s_axi_arsize                   (s_axi_arsize      ),
.s_axi_arburst                  (s_axi_arburst     ),
.s_axi_arlock                   (s_axi_arlock      ),
.s_axi_arcache                  (s_axi_arcache     ),
.s_axi_arprot                   (s_axi_arprot      ),
.s_axi_arqos                    (4'h0              ),
.s_axi_arvalid                  (s_axi_arvalid     ),
.s_axi_arready                  (s_axi_arready     ),
// Slave Interface Read Data Ports
.s_axi_rid                      (s_axi_rid         ),
.s_axi_rdata                    (s_axi_rdata       ),
.s_axi_rresp                    (s_axi_rresp       ),
.s_axi_rlast                    (s_axi_rlast       ),
.s_axi_rvalid                   (s_axi_rvalid      ),
.s_axi_rready                   (s_axi_rready      ),
//DEBUG       
.wrlvl_dq_check                 (wrlvl_dq_check    ) ,
.rd_level_dqs_check             (rd_level_dqs_check) ,
.init_cur_state                 (init_cur_state    ) ,
.idelay_ld                      (idelay_ld         ) ,
.mpr_rdlvl_dly                  (mpr_rdlvl_dly     ) ,
.cal_done                       (cal_done          ) 
);

//***************************************************************************
// debayer
//***************************************************************************


wire        rgb_vs;
wire        rgb_hs;
wire        rgb_de;
wire        rgb_valid;
wire [47:0] rgb_datax2;


debayer_top_2to1 debayer_top
(
	.in_pclk		  (vid_clk_dvi2),//(i_mipi_rx_pclk ),
	.in_rstn		  (vid_rst_n	),
	
	.raw_vs_i		  (ch0_vs		      ),
	.raw_hs_i		  (ch0_hs		      ),
	.raw_de_i		  (ch0_de		      ),
	.raw_valid_i	(ch0_de	        ),
	.raw_datax4_i	({ch0_b,ch0_g}	),
	
	.rgb_vs_o		  (rgb_vs         ),
	.rgb_hs_o		  (rgb_hs         ),
	.rgb_de_o		  (rgb_de         ),
	.rgb_valid_o	(rgb_valid      ),
	.rgb_datax2_o (rgb_datax2     )//b,g,r,b,g,r
);
// Match the manufacturer's HDMI mapping: the camera pair is BGR.
// Convert to canonical RGB here, before grayscale/edges/overlay processing.
reg vid_cnt = 'd0;
reg [7:0] hdmi_tx_rdata ;
reg [7:0] hdmi_tx_gdata ;
reg [7:0] hdmi_tx_bdata ;
reg hdmi_tx_vs;
reg hdmi_tx_hs;
reg hdmi_tx_de;
always @(posedge hdmi_tx_slow_clk or negedge vid_rst_n)
begin
  if (!vid_rst_n) begin
    vid_cnt <= 1'b0;
    hdmi_tx_rdata <= 0; hdmi_tx_gdata <= 0; hdmi_tx_bdata <= 0;
    hdmi_tx_vs <= 0; hdmi_tx_hs <= 0; hdmi_tx_de <= 0;
  end else begin
    vid_cnt <= ~vid_cnt;
    if (vid_cnt)
      {hdmi_tx_bdata,hdmi_tx_gdata,hdmi_tx_rdata} <= rgb_datax2[23:0];
    else
      {hdmi_tx_bdata,hdmi_tx_gdata,hdmi_tx_rdata} <= rgb_datax2[47:24];
    hdmi_tx_vs <= rgb_vs;
    hdmi_tx_hs <= rgb_hs;
    hdmi_tx_de <= rgb_de;
  end
end

// The panel path below follows the manufacturer v3.5 design.  The DSI
// wrapper raises pixel_data_en only after the 169-command panel sequence and
// the vendor video delay have completed.  Keep the menu generator quiescent
// until that point, while leaving the DSI pixel reset sequence unchanged.
wire pixel_data_en;
assign vid_rst_n=pixel_data_en;
(* async_reg="true" *) reg [2:0] panel_menu_ready;
always @(posedge vid_clk_dvi2 or negedge w_arstn)
 if(!w_arstn) panel_menu_ready<=0;
 else panel_menu_ready<={panel_menu_ready[1:0],pixel_data_en};
wire menu_rst_n=panel_menu_ready[2];
wire [3:0] menu_page;
wire [2:0] menu_cursor;
wire menu_feedback,menu_action_valid;
wire menu_algorithm_sobel,menu_ocr_enable,menu_ocr_toggle;
wire [4:0] digit_options;
wire motion_video=digit_options[4:3]==1,native_digit_video=digit_options[4:3]==2;
wire ocr_active,ocr_busy,ocr_done,digit_seek,digit_seek_ready;
wire [3:0] ocr_status,ocr_count;wire [39:0] ocr_digits;
wire [8:0] ocr_progress,ocr_best,digit_wanted,digit_count,digit_display;
wire digit_recording,digit_display_valid;wire [67:0] digit_result;
reg previous_ocr_toggle;
always @(posedge hdmi_tx_slow_clk or negedge vid_rst_n)
 if(!vid_rst_n)previous_ocr_toggle<=0;else previous_ocr_toggle<=digit_options[1];
wire ocr_start=digit_options[2] && digit_options[1]!=previous_ocr_toggle;
digit_mailbox #(.W(5)) u_digit_options(.src_clk(vid_clk_dvi2),.dst_clk(hdmi_tx_slow_clk),.rst_n(vid_rst_n),
 .value({menu_recognition_mode,menu_ocr_enable,menu_ocr_toggle,menu_algorithm_sobel}),.snapshot(digit_options),.settled());
ocr_clip_bridge u_digit_bridge(.core_clk(core_clk),.video_clk(hdmi_tx_slow_clk),.rst_n(vid_rst_n),
 .command_valid(replay_command_valid),.command_id(replay_command_id),
 .core_count(clip_status_axi[23:15]),.core_recording(clip_status_axi[1]),.core_display_index(core_digit_index),.core_display_valid(core_digit_valid),
 .seek_valid(digit_seek),.seek_index(digit_wanted),.seek_ready(digit_seek_ready),.core_seek_valid(core_digit_seek),.core_seek_index(core_digit_seek_index),
 .saved_count(digit_count),.display_index(digit_display),.recording(digit_recording),.display_valid(digit_display_valid));
digit_mailbox #(.W(68)) u_digit_results(.src_clk(hdmi_tx_slow_clk),.dst_clk(vid_clk_dvi2),.rst_n(vid_rst_n),
 .value({ocr_status,ocr_count,ocr_digits,ocr_best,ocr_progress,ocr_busy,ocr_active}),.snapshot(digit_result),.settled());
wire [3:0] menu_action_id;
wire menu_hs,menu_vs,menu_de;
wire [47:0] menu_rgb;
wire [2:0] shape_status_menu;wire shape_busy_menu;
wire [11:0] shape_radius_menu,shape_length_menu,shape_width_menu;
wire shape_frame_start,shape_canny,shape_valid,shape_edge;
wire digit_ink_valid,digit_ink;wire [15:0] digit_ink_x,digit_ink_y;
wire [15:0] shape_x,shape_y;
wire shape_boxes_valid;wire [2:0] shape_boxes_status;wire [27:0] shape_circle_box,shape_rectangle_box;
wire [11:0] shape_radius_pixel,shape_length_pixel,shape_width_pixel;

// The MIPI menu controls the independent HDMI video output.  Keep the
// selected mode in the menu clock domain; action IDs 1/2/3 are generated by
// the Original / Edge / Split entries on the first-level menu.
localparam [1:0] HDMI_MODE_ORIGINAL = 2'd0;
localparam [1:0] HDMI_MODE_EDGE     = 2'd1;
localparam [1:0] HDMI_MODE_SPLIT    = 2'd2;
localparam [1:0] HDMI_MODE_OVERLAY  = 2'd3;
localparam [10:0] THRESHOLD_MIN     = 11'd8;
localparam [10:0] THRESHOLD_MAX     = 11'd128;
localparam [10:0] THRESHOLD_STEP    = 11'd2;
reg menu_shape_mode;
reg [10:0] menu_threshold;
always @(posedge vid_clk_dvi2 or negedge menu_rst_n) begin
 if(!menu_rst_n) begin
   menu_hdmi_mode <= HDMI_MODE_ORIGINAL;
   menu_threshold <= THRESHOLD_MIN;menu_shape_mode<=0;
 end
 else if(menu_action_valid) begin
   if(menu_action_id==4'd15)menu_shape_mode<=1;
   else if(menu_action_id!=4'd4 && menu_action_id!=4'd5)menu_shape_mode<=0;
   if(menu_action_id!=14 || menu_recognition_mode==0)case(menu_action_id)
     4'd1: menu_hdmi_mode <= HDMI_MODE_ORIGINAL;
     4'd2: menu_hdmi_mode <= HDMI_MODE_EDGE;
     4'd3: menu_hdmi_mode <= HDMI_MODE_SPLIT;
     4'd0,4'd13:begin menu_hdmi_mode<=HDMI_MODE_ORIGINAL;end
     4'd9: menu_hdmi_mode <= HDMI_MODE_OVERLAY;
     4'd15: menu_hdmi_mode <= HDMI_MODE_SPLIT;
     4'd6,4'd7,4'd8,4'd10,4'd11,4'd12,4'd14: menu_hdmi_mode <= HDMI_MODE_ORIGINAL;
     default: menu_hdmi_mode <= menu_hdmi_mode;
   endcase
   if(menu_action_id==4'd4 && menu_threshold<THRESHOLD_MAX)
     menu_threshold <= menu_threshold+THRESHOLD_STEP;
   else if(menu_action_id==4'd5 && menu_threshold>THRESHOLD_MIN)
     menu_threshold <= menu_threshold-THRESHOLD_STEP;
 end
end
replay_command_cdc u_replay_commands(
 .src_clk(vid_clk_dvi2),.dst_clk(core_clk),.rst_n(vid_rst_n),
 .src_valid(menu_action_valid),.src_id(menu_action_id),.src_ready(),
 .dst_valid(replay_command_valid),.dst_id(replay_command_id));
(* async_reg="true" *) reg [3:0] replay_status_meta,replay_status_menu,replay_count_meta,replay_count_menu;
(* async_reg="true" *) reg [2:0] replay_selected_meta,replay_selected_menu;
always @(posedge vid_clk_dvi2 or negedge menu_rst_n) begin
 if(!menu_rst_n) begin
   replay_status_meta<=0;replay_status_menu<=0;replay_count_meta<=0;replay_count_menu<=0;
   replay_selected_meta<=0;replay_selected_menu<=0;
 end else begin
   replay_status_meta<=replay_status_axi;replay_status_menu<=replay_status_meta;
   replay_count_meta<=replay_count_axi;replay_count_menu<=replay_count_meta;
   replay_selected_meta<=replay_selected_axi;replay_selected_menu<=replay_selected_meta;
 end
end
clip_status_cdc u_clip_status(.src_clk(core_clk),.dst_clk(vid_clk_dvi2),.rst_n(menu_rst_n),.value(clip_status_axi),.snapshot(clip_status_menu));
clip_status_cdc #(.W(3)) u_playback_options(.src_clk(vid_clk_dvi2),.dst_clk(core_clk),.rst_n(menu_rst_n),
 .value({menu_playback_reverse,menu_playback_speed}),.snapshot(playback_options_axi));
menu_control #(.DEBOUNCE_MAX(22'd1399999)) u_menu_control(.clk(vid_clk_dvi2),.rst_n(menu_rst_n),.key_down_n(i_arstn),.key_ok_n(key_dec_n),
 .recognition_busy(digit_result[1]),
 .recognition_mode(menu_recognition_mode),
 .playback_speed(menu_playback_speed),.playback_reverse(menu_playback_reverse),
 .algorithm_sobel(menu_algorithm_sobel),.ocr_enable(menu_ocr_enable),.ocr_request_toggle(menu_ocr_toggle),
 .page(menu_page),.cursor(menu_cursor),.feedback(menu_feedback),.action_valid(menu_action_valid),.action_id(menu_action_id));
menu_video #(.MAX_DIGITS(10)) u_menu_video(.ocr_status(digit_result[67:64]),.ocr_count(digit_result[67:64]==2 ? digit_result[63:60]:4'd0),
 .ocr_digits(digit_result[59:20]),.ocr_frame(digit_result[1] && digit_result[10:2]!=0 ? digit_result[10:2]-1'b1:digit_result[19:11]),.ocr_progress(digit_result[10:2]),.clip_status(clip_status_menu[27:24]),.clip_count(clip_status_menu[23:15]),.clip_selected(clip_status_menu[14:6]),.clip_seconds(clip_status_menu[5:2]),.clip_paused(clip_status_menu[0]),.shape_status(shape_status_menu),.shape_circle_radius_px(shape_radius_menu),
 .shape_rectangle_length_px(shape_length_menu),.shape_rectangle_width_px(shape_width_menu),
 .clk(vid_clk_dvi2),.rst_n(menu_rst_n),.page(menu_page),.cursor(menu_cursor),.feedback(menu_feedback),.action_id(menu_action_id),
 .replay_status(replay_status_menu),.replay_count(replay_count_menu),.replay_selected(replay_selected_menu),
 .hs(menu_hs),.vs(menu_vs),.de(menu_de),.rgb_pair(menu_rgb));
wire panel_raster_seen;
panel_hs_monitor #(.QUIET_CYCLES(7000000)) u_menu_activity_monitor(
 .clk(vid_clk_dvi2),.rst_n(menu_rst_n),.clock_enable(1'b1),
 .data_enable({4{menu_de}}),.active(panel_raster_seen));

reg [25:0] panel_alive=0;
always @(posedge core_clk) panel_alive<=panel_alive+1'b1;
wire panel_hs_seen;
panel_hs_monitor #(.QUIET_CYCLES(12500000)) u_panel_hs_monitor(
 .clk(i_mipi_tx_pclk),.rst_n(w_arstn),.clock_enable(mipi_dp_clk_HS_OE),
 .data_enable({mipi_dp_data3_HS_OE,mipi_dp_data2_HS_OE,mipi_dp_data1_HS_OE,mipi_dp_data0_HS_OE}),.active(panel_hs_seen));
assign led[0]=w_arstn ? ~panel_alive[25]:1'b1;
// Active-low LED1 latches a real raster FIFO starvation until reset.
assign led[1]=~display_fifo_fault;
assign led[2]=~panel_raster_seen;
assign led[3]=~panel_hs_seen;

// EDGE algorithm runs at one RGB pixel per 140 MHz HDMI pixel clock.
wire edge_hs, edge_vs, edge_de;
wire [7:0] edge_r, edge_g, edge_b;
wire split_hs, split_vs, split_de;
wire [7:0] split_r, split_g, split_b;

// menu_hdmi_mode is static between key presses.  Synchronize it into the
// 140 MHz HDMI pixel domain; demo_edge_video latches the value only at a
// delayed frame boundary, so a selection cannot tear the current frame.
(* async_reg="true" *) reg [1:0] hdmi_mode_meta, hdmi_mode_sync;
(* async_reg="true" *) reg [10:0] threshold_meta, threshold_sync;
reg [10:0] active_threshold;
reg hdmi_vs_d;
(* async_reg="true" *)reg shape_meta,shape_sync;
always @(posedge hdmi_tx_slow_clk or negedge vid_rst_n) begin
 if(!vid_rst_n) begin
   hdmi_mode_meta<=HDMI_MODE_ORIGINAL;hdmi_mode_sync<=HDMI_MODE_ORIGINAL;
   threshold_meta<=THRESHOLD_MIN;threshold_sync<=THRESHOLD_MIN;
   active_threshold<=THRESHOLD_MIN;hdmi_vs_d<=1'b0;shape_meta<=0;shape_sync<=0;
 end else begin
   hdmi_mode_meta<=effective_hdmi_mode;hdmi_mode_sync<=hdmi_mode_meta;
   threshold_meta<=menu_threshold;threshold_sync<=threshold_meta;
   hdmi_vs_d<=hdmi_tx_vs;
   shape_meta<=menu_shape_mode;shape_sync<=shape_meta;
   if(hdmi_tx_vs && !hdmi_vs_d)begin active_threshold<=threshold_sync;end
 end
end
`include "rgb_detail.v"
wire detail_hs,detail_vs,detail_de;wire [7:0] detail_r,detail_g,detail_b;
rgb_detail u_camera_detail(.clk(hdmi_tx_slow_clk),.rst_n(vid_rst_n),
 .in_hs(hdmi_tx_hs),.in_vs(hdmi_tx_vs),.in_de(hdmi_tx_de),.r(hdmi_tx_rdata),.g(hdmi_tx_gdata),.b(hdmi_tx_bdata),
 .out_hs(detail_hs),.out_vs(detail_vs),.out_de(detail_de),.out_r(detail_r),.out_g(detail_g),.out_b(detail_b));
wire hdmi_algorithm_sobel;
wire native_digit_split=native_digit_video && read_hold_layout && read_split_layout;
demo_edge_video #(
    .WIDTH(MAX_HRES), .HEIGHT(MAX_VRES), .REGIONAL(1),
    .H_TOTAL(2*(MAX_HRES/2 + HFP/2 + HSP + HBP/2))
) u_edge_video (
    .split_layout(read_split_layout),.motion_layout(read_motion_layout),.tile_score(edge_tile_score),.tile_ready(edge_tile_ready),.tile_index(edge_tile_index),.tile_row(edge_tile_row),.prefetch_row(edge_prefetch_row),
    .clk(hdmi_tx_slow_clk), .rst_n(vid_rst_n),
    .r(detail_r), .g(detail_g), .b(detail_b),
    .digit_view(native_digit_split),.digit_process(ocr_active),
    .high_threshold((ocr_active || native_digit_split) ? 11'd24:active_threshold), .display_mode(hdmi_mode_sync), .canny_only(shape_sync || ocr_active),
    .algorithm_sobel(digit_options[0]),.soft_ink(ocr_active && !native_digit_video),.display_sobel(hdmi_algorithm_sobel),
    .in_hs(detail_hs), .in_vs(detail_vs), .in_de(detail_de),
    .out_hs(split_hs), .out_vs(split_vs), .out_de(split_de),
    .ink_valid(digit_ink_valid),.ink_bit(digit_ink),.ink_x(digit_ink_x),.ink_y(digit_ink_y),
    .analysis_frame_start(shape_frame_start),.analysis_canny(shape_canny),
    .analysis_valid(shape_valid),.analysis_edge(shape_edge),.analysis_x(shape_x),.analysis_y(shape_y),
    .out_r(split_r), .out_g(split_g), .out_b(split_b)
);
// Geometry DFS, digit run labels and digit features share one scratchpad.
wire [6:0] digit_ra,digit_wa,shape_ra,shape_wa;
wire digit_we,shape_we;wire [15:0] digit_data,shape_data;
reg [15:0] analysis_ram[0:127];reg [15:0] analysis_q;
always @(posedge hdmi_tx_slow_clk)begin
 analysis_q<=analysis_ram[ocr_active ? digit_ra:shape_ra];
 if(ocr_active ? digit_we:shape_we)analysis_ram[ocr_active ? digit_wa:shape_wa]<=ocr_active ? digit_data:shape_data;
end
wire [23:0] digit_quality;
digit_frame_quality #(.WIDTH(MAX_HRES),.HEIGHT(MAX_VRES)) u_digit_quality(.clk(hdmi_tx_slow_clk),.rst_n(vid_rst_n),
 .vs(detail_vs),.de(detail_de),.r(detail_r),.g(detail_g),.b(detail_b),.quality(digit_quality));
wire [439:0] ocr_boxes;
clip_digit_scanner #(.MAX_DIGITS(10),.WIDTH(MAX_HRES),.HEIGHT(MAX_VRES)) u_digit_scanner(
 .store_q(analysis_q),.store_ra(digit_ra),.store_wa(digit_wa),.store_we(digit_we),.store_data(digit_data),
 .clk(hdmi_tx_slow_clk),.rst_n(vid_rst_n),.start(ocr_start),.cancel(!digit_options[2]),
 .native_mode(native_digit_video),.native_valid(native_digit_split),.native_split(1'b1),
 .frame_start(shape_frame_start),.in_valid(digit_ink_valid),.ink(digit_ink),.x(digit_ink_x),.y(digit_ink_y),
 .saved_count(digit_count),.display_index(digit_display),.display_valid(digit_display_valid),.recording(digit_recording),.seek_ready(digit_seek_ready),.frame_quality(digit_quality),
 .seek_valid(digit_seek),.seek_index(digit_wanted),.active(ocr_active),.busy(ocr_busy),.done(ocr_done),.status(ocr_status),.best_count(ocr_count),.progress(ocr_progress),.best_index(ocr_best),.best_digits(ocr_digits),.best_boxes(ocr_boxes));
shape_recognition_cdc #(.EXTERNAL_STACK(1),.WIDTH(MAX_HRES),.HEIGHT(MAX_VRES),.BLOCK(24),.FOREGROUND_MODE(1)) u_shapes(
 .stack_grant(!ocr_active),.stack_q(analysis_q),.stack_ra(shape_ra),.stack_wa(shape_wa),.stack_we(shape_we),.stack_data(shape_data),
 .menu_clk(vid_clk_dvi2),.pixel_clk(hdmi_tx_slow_clk),.rst_n(menu_rst_n),
 .request(menu_action_valid && menu_action_id==4'd15),
 .frame_start(shape_frame_start),.canny_active(shape_canny),.edge_valid(shape_valid && (!read_split_layout || (shape_x<MAX_HRES/2 && shape_y>=MAX_VRES/4 && shape_y<3*MAX_VRES/4))),
 .edge_bit(shape_edge),.edge_x(read_split_layout ? shape_x*2-shape_x[0]:shape_x),.edge_y(read_split_layout ? (shape_y-MAX_VRES/4)*2-((shape_y-MAX_VRES/4)%2):shape_y),
 .menu_status(shape_status_menu),.menu_busy(shape_busy_menu),
 .menu_circle_radius_px(shape_radius_menu),.menu_rectangle_length_px(shape_length_menu),.menu_rectangle_width_px(shape_width_menu),
 .pixel_box_valid(shape_boxes_valid),.pixel_box_status(shape_boxes_status),
 .pixel_circle_radius_px(shape_radius_pixel),.pixel_rectangle_length_px(shape_length_pixel),.pixel_rectangle_width_px(shape_width_pixel),
 .pixel_circle_box_grid(shape_circle_box),.pixel_rectangle_box_grid(shape_rectangle_box));
wire box_hs,box_vs,box_de;wire [7:0] box_r,box_g,box_b;
wire [11:0] circle_label_x,circle_label_y,rectangle_label_x,rectangle_label_y;
shape_box_overlay #(.WIDTH(MAX_HRES),.HEIGHT(MAX_VRES),.BLOCK(24)) u_shape_boxes(
 .clk(hdmi_tx_slow_clk),.rst_n(vid_rst_n),.in_hs(split_hs),.in_vs(split_vs),.in_de(split_de),.in_r(split_r),.in_g(split_g),.in_b(split_b),
 .enable(shape_sync && !motion_video && !native_digit_video),.split_layout(read_split_layout),.box_valid(shape_boxes_valid),.box_status(shape_boxes_status),
 .motion_enable(motion_video),.motion_layout(read_motion_layout),
 .digit_enable(digit_options[2] && ocr_status==2),.digit_native(native_digit_video),
 .digit_count(ocr_count),.digit_boxes(ocr_boxes),
 .circle_label_x(circle_label_x),.circle_label_y(circle_label_y),.rectangle_label_x(rectangle_label_x),.rectangle_label_y(rectangle_label_y),
 .circle_box_grid(shape_circle_box),.rectangle_box_grid(shape_rectangle_box),
 .out_hs(box_hs),.out_vs(box_vs),.out_de(box_de),.out_r(box_r),.out_g(box_g),.out_b(box_b));
// Show the frame-active threshold in every HDMI view.  The OSD samples the
// threshold on the matching delayed VS and delays sync/RGB together by one clk.
`include "original_luma_sharpen.v"
wire sharp_hs,sharp_vs,sharp_de;wire [7:0] sharp_r,sharp_g,sharp_b;
original_luma_sharpen u_original_sharpen(.clk(hdmi_tx_slow_clk),.rst_n(vid_rst_n),
 .enable(hdmi_mode_sync==HDMI_MODE_ORIGINAL && !shape_sync),
 .in_hs(box_hs),.in_vs(box_vs),.in_de(box_de),.in_r(box_r),.in_g(box_g),.in_b(box_b),
 .out_hs(sharp_hs),.out_vs(sharp_vs),.out_de(sharp_de),.out_r(sharp_r),.out_g(sharp_g),.out_b(sharp_b));
demo_threshold_osd #(.WIDTH(MAX_HRES),.MAX_DIGITS(10)) u_threshold_osd (
 .shape_enable(shape_sync && shape_boxes_valid && !motion_video && !native_digit_video),.shape_status(shape_boxes_status),
 .circle_radius_px(shape_radius_pixel),.rectangle_length_px(shape_length_pixel),.rectangle_width_px(shape_width_pixel),
 .circle_x(circle_label_x),.circle_y(circle_label_y),.rectangle_x(rectangle_label_x),.rectangle_y(rectangle_label_y),
 .digits_enable(digit_options[2]),.digit_status(ocr_status),.digit_count(ocr_count),.digit_values(ocr_digits),
 .clk(hdmi_tx_slow_clk), .rst_n(vid_rst_n), .threshold(active_threshold),.algorithm_sobel(hdmi_algorithm_sobel),
 .in_hs(sharp_hs), .in_vs(sharp_vs), .in_de(sharp_de),
 .in_r(sharp_r), .in_g(sharp_g), .in_b(sharp_b),
 .out_hs(edge_hs), .out_vs(edge_vs), .out_de(edge_de),
 .out_r(edge_r), .out_g(edge_g), .out_b(edge_b)
);
//==============================================================================
// MIPI DSI
//==============================================================================
`ifdef UNUSED_OLD_PANEL_PATH
// signal 

reg		[25:0]	r_rst_cnt;

wire	[31:0]	w_axi_rdata;
wire			w_axi_awready;
wire			w_axi_wready;
wire			w_axi_arready;
wire			w_axi_rvalid;
wire			w_axi_bvalid;

wire	[6:0]	w_axi_awaddr;
wire			w_axi_awvalid;
wire	[31:0]	w_axi_wdata;
wire			w_axi_wvalid;
wire			w_axi_bready;
wire	[6:0]	w_axi_araddr;
wire			w_axi_arvalid;
wire			w_axi_rready;

wire			w_confdone;


assign  LCD_POWER 			= power_on_rst_n;
assign	LCD_RST_P	      = ~diag_link_reset_n;//~r_rst_cnt[23]; LCD复位先释放，然后再释放MIPI 的复位
assign	mipi_dp_clk_RST		= ~diag_link_reset_n;
assign	mipi_dp_data0_RST	= ~diag_link_reset_n;
assign	mipi_dp_data1_RST	= ~diag_link_reset_n;
assign	mipi_dp_data2_RST	= ~diag_link_reset_n;
assign	mipi_dp_data3_RST	= ~diag_link_reset_n;
////////////////////////////////////////////////////////////////
always@(posedge i_mipi_clk or  negedge w_arstn )
begin
  if ( !w_arstn ) begin
    r_rst_cnt	<= 'd0;
  end else 		
    r_rst_cnt	<= r_rst_cnt[25] ? r_rst_cnt :r_rst_cnt + 1'b1;
end

wire axi_rst_n = r_rst_cnt[25];

reg [26:0] dly_cnt = 'd0;

always @( posedge vid_clk_dvi2 or negedge w_arstn )
begin
  if( !w_arstn )
    dly_cnt <= 'd0;
  else if( w_confdone )
    dly_cnt <= dly_cnt[26] ? dly_cnt :(dly_cnt + 1'b1);
  else 
    dly_cnt <= 'd0;
end 

assign vid_rst_n = dly_cnt[26];



// Panel driver initialization
panel_config_j7
#(
  .INITIAL_CODE	("Panel_J7_profile_0.mem"),
  .REG_DEPTH		(9'd510)
)
inst_panel_config
(
  .profile_id(panel_profile),
  .i_axi_clk		(i_mipi_clk		),
  .i_restn		(diag_config_reset_n),
  
  .i_axi_awready	(w_axi_awready	),
  .i_axi_wready	(w_axi_wready	),
  .i_axi_bvalid	(w_axi_bvalid	),
  .o_axi_awaddr	(w_axi_awaddr	),
  .o_axi_awvalid	(w_axi_awvalid	),
  .o_axi_wdata	(w_axi_wdata	),
  .o_axi_wvalid	(w_axi_wvalid	),
  .o_axi_bready	(w_axi_bready	),
  
  .i_axi_arready	(w_axi_arready	),
  .i_axi_rdata	(w_axi_rdata	),
  .i_axi_rvalid	(w_axi_rvalid	),
  .o_axi_araddr	(w_axi_araddr	),
  .o_axi_arvalid	(w_axi_arvalid	),
  .o_axi_rready	(w_axi_rready	),
  
  .o_addr_cnt		(			),
  .o_state        (diag_config_state),
  .o_diag_addr    (diag_config_addr),
  .o_diag_status  (diag_config_status),
  .o_confdone		(w_confdone	),
  
  .i_dbg_we		(0	),
  .i_dbg_din		(0	),
  .i_dbg_addr		(0	),
  .o_dbg_dout		(	),
  .i_dbg_reconfig	(0	)
);

wire hs;
wire vs;
wire de;
wire [7:0] rgb_r;
wire [7:0] rgb_g;
wire [7:0] rgb_b;
  
  // color_bar_rgb #(
  // .HS_POLORY 		(1'b1		),
  // .VS_POLORY 		(1'b1		),
  // .H_FRONT_PORCH 	(HFP		),///2
  // .H_SYNC 		(HSP		),//
  // .H_VALID 		(MAX_HRES	),//
  // .H_BACK_PORCH 	(HBP		),//
  // .V_FRONT_PORCH 	(VFP		),
  // .V_SYNC 		(VSP		),
  // .V_VALID 		(MAX_VRES	),
  // .V_BACK_PORCH 	(VBP		),
  // .TEST_MODE 		(2'd2)
  // )u_color_bar_rgb1(
  // /*i*/.clk	(vid_clk_dvi2),//(vid_clk),
  // /*i*/.rst_n	(vid_rst_n),
  // /*o*/.hs	(hs),
  // /*o*/.vs	(vs),
  // /*o*/.de	(de),
  // // /*O*/.h_cnt (h_cnt),
  // // /*O*/.v_cnt (v_cnt),
  // /*o*/.rgb_r	(rgb_r),    //像素数据、红色分量
  // /*o*/.rgb_g	(rgb_g),    //像素数据、绿色分量
  // /*o*/.rgb_b (rgb_b)    //像素数据、蓝色分量
  
  // );

// MIPI DSI TX Channel
dsi_tx
#(
)
inst_efx_dsi_tx
(
  .reset_n			  (diag_link_reset_n),
  .clk				  (i_mipi_clk		),	// 100
  .reset_byte_HS_n	         (diag_link_reset_n),
  .clk_byte_HS		  (i_mipi_tx_pclk	),	// 800/8=100 MHz
  // Keep the pixel/video side in reset until panel_config has completed.
  // Efinix's DSI TX startup sequence requires reset_pixel_n to be the last
  // reset released; menu_rst_n is synchronized to clk_pixel.
  .reset_pixel_n		(menu_rst_n),
  .clk_pixel			  (i_mipi_rx_pclk	),  // Free-running USER_PLL output, 50 MHz, 2 pixels/clock
  // LVDS clock lane   
  .Tx_LP_CLK_P		  (mipi_dp_clk_LP_P_OUT),
  .Tx_LP_CLK_P_OE   (mipi_dp_clk_LP_P_OE),
  .Tx_LP_CLK_N		  (mipi_dp_clk_LP_N_OUT),
  .Tx_LP_CLK_N_OE   (mipi_dp_clk_LP_N_OE),
  .Tx_HS_C          (mipi_dp_clk_HS_OUT),
  .Tx_HS_enable_C	  (mipi_dp_clk_HS_OE),
  
  // ----- DLane -----------
  // LVDS data lane
  .Tx_LP_D_P			({mipi_dp_data3_LP_P_OUT, mipi_dp_data2_LP_P_OUT, mipi_dp_data1_LP_P_OUT, mipi_dp_data0_LP_P_OUT}),
  .Tx_LP_D_P_OE       ({mipi_dp_data3_LP_P_OE, mipi_dp_data2_LP_P_OE, mipi_dp_data1_LP_P_OE, mipi_dp_data0_LP_P_OE}),
  .Tx_LP_D_N			({mipi_dp_data3_LP_N_OUT, mipi_dp_data2_LP_N_OUT, mipi_dp_data1_LP_N_OUT, mipi_dp_data0_LP_N_OUT}),
  .Tx_LP_D_N_OE       ({mipi_dp_data3_LP_N_OE, mipi_dp_data2_LP_N_OE, mipi_dp_data1_LP_N_OE, mipi_dp_data0_LP_N_OE}),
  .Tx_HS_D_0			(mipi_dp_data0_HS_OUT),
  .Tx_HS_D_1			(mipi_dp_data1_HS_OUT),
  .Tx_HS_D_2			(mipi_dp_data2_HS_OUT),
  .Tx_HS_D_3			(mipi_dp_data3_HS_OUT),
  // control signal to LVDS IO
  .Tx_HS_enable_D		({mipi_dp_data3_HS_OE, mipi_dp_data2_HS_OE, mipi_dp_data1_HS_OE, mipi_dp_data0_HS_OE}),
  .Rx_LP_D_P			(mipi_dp_data0_LP_P_IN),
  .Rx_LP_D_N			(mipi_dp_data0_LP_N_IN),
  
  //AXI4-Lite Interface
  .axi_clk			(i_mipi_clk		), 
  .axi_reset_n		(diag_link_reset_n),
  .axi_awaddr			(w_axi_awaddr	       ),//Write Address. byte address.
  .axi_awvalid		(w_axi_awvalid	),//Write address valid.
  .axi_awready		(w_axi_awready	),//Write address ready.
  .axi_wdata			(w_axi_wdata		),//Write data bus.
  .axi_wvalid			(w_axi_wvalid		),//Write valid.
  .axi_wready			(w_axi_wready		),//Write ready.

  .axi_bvalid			(w_axi_bvalid		),//Write response valid.
  .axi_bready			(w_axi_bready		),//Response ready.      
  .axi_araddr			(w_axi_araddr		),//Read address. byte address.
  .axi_arvalid		(w_axi_arvalid	),//Read address valid.
  .axi_arready		(w_axi_arready	),//Read address ready.
  .axi_rdata			(w_axi_rdata		),//Read data.
  .axi_rvalid			(w_axi_rvalid		),//Read valid.
  .axi_rready			(w_axi_rready		),//Read ready.

  .hsync(~menu_hs),
  .vsync(~menu_vs),
  .vc				      (2'b0			),
  .datatype			  (6'h3E			),
  .pixel_data         ({16'd0,menu_rgb[31:24],menu_rgb[39:32],menu_rgb[47:40],menu_rgb[7:0],menu_rgb[15:8],menu_rgb[23:16]}),
  .pixel_data_valid (menu_de),
  .haddr			(1920		),
  .TurnRequest_dbg          (1'b0			),
  .TurnRequest_done	       (),
  .mipi_debug_in            (32'd0),
  .mipi_debug_out           (panel_ip_debug),
  .irq				()
);
// ch0_vs		    
// ch0_hs		    
// ch0_de		    
// ch0_de	      
// {ch0_g,ch0_b}
`endif

// Manufacturer v3.5 J7 display path.  The wrapper contains the proven reset,
// AXI configuration and post-initialization delay sequence used by the working
// reference bitstream.  menu_rgb is converted from RGB/RGB to the BGR/BGR byte
// order produced by the original debayer pipeline.
dsi_tx_top #(
  .HACT(MAX_HRES), .VACT(MAX_VRES),
  .HSP(HSP), .HBP(HBP), .HFP(HFP),
  .VSP(VSP), .VBP(VBP), .VFP(VFP)
) u_dsi_tx_v35_menu (
  .rst_n(w_arstn),
  .i_mipi_clk(i_mipi_clk),
  .i_mipi_tx_pclk(i_mipi_tx_pclk),
  .i_sysclk(core_clk),
  .i_sysclk_div_2(vid_clk_dvi2),
  .pixel_vs_i(menu_vs),
  .pixel_hs_i(menu_hs),
  .pixel_de_i(menu_de),
  .pixel_data_i({16'd0,
    menu_rgb[31:24],menu_rgb[39:32],menu_rgb[47:40],
    menu_rgb[7:0],menu_rgb[15:8],menu_rgb[23:16]}),
  .pixel_data_en(pixel_data_en),
  .mipi_dp_data0_LP_N_IN(mipi_dp_data0_LP_N_IN),
  .mipi_dp_data0_LP_P_IN(mipi_dp_data0_LP_P_IN),
  .LCD_POWER(LCD_POWER),
  .LCD_RST_P(LCD_RST_P),
  .mipi_dp_clk_HS_OE(mipi_dp_clk_HS_OE),
  .mipi_dp_clk_HS_OUT(mipi_dp_clk_HS_OUT),
  .mipi_dp_clk_LP_N_OE(mipi_dp_clk_LP_N_OE),
  .mipi_dp_clk_LP_N_OUT(mipi_dp_clk_LP_N_OUT),
  .mipi_dp_clk_LP_P_OE(mipi_dp_clk_LP_P_OE),
  .mipi_dp_clk_LP_P_OUT(mipi_dp_clk_LP_P_OUT),
  .mipi_dp_clk_RST(mipi_dp_clk_RST),
  .mipi_dp_data0_HS_OE(mipi_dp_data0_HS_OE),
  .mipi_dp_data0_HS_OUT(mipi_dp_data0_HS_OUT),
  .mipi_dp_data0_LP_N_OE(mipi_dp_data0_LP_N_OE),
  .mipi_dp_data0_LP_N_OUT(mipi_dp_data0_LP_N_OUT),
  .mipi_dp_data0_LP_P_OE(mipi_dp_data0_LP_P_OE),
  .mipi_dp_data0_LP_P_OUT(mipi_dp_data0_LP_P_OUT),
  .mipi_dp_data0_RST(mipi_dp_data0_RST),
  .mipi_dp_data1_HS_OE(mipi_dp_data1_HS_OE),
  .mipi_dp_data1_HS_OUT(mipi_dp_data1_HS_OUT),
  .mipi_dp_data1_LP_N_OE(mipi_dp_data1_LP_N_OE),
  .mipi_dp_data1_LP_N_OUT(mipi_dp_data1_LP_N_OUT),
  .mipi_dp_data1_LP_P_OE(mipi_dp_data1_LP_P_OE),
  .mipi_dp_data1_LP_P_OUT(mipi_dp_data1_LP_P_OUT),
  .mipi_dp_data1_RST(mipi_dp_data1_RST),
  .mipi_dp_data2_HS_OE(mipi_dp_data2_HS_OE),
  .mipi_dp_data2_HS_OUT(mipi_dp_data2_HS_OUT),
  .mipi_dp_data2_LP_N_OE(mipi_dp_data2_LP_N_OE),
  .mipi_dp_data2_LP_N_OUT(mipi_dp_data2_LP_N_OUT),
  .mipi_dp_data2_LP_P_OE(mipi_dp_data2_LP_P_OE),
  .mipi_dp_data2_LP_P_OUT(mipi_dp_data2_LP_P_OUT),
  .mipi_dp_data2_RST(mipi_dp_data2_RST),
  .mipi_dp_data3_HS_OE(mipi_dp_data3_HS_OE),
  .mipi_dp_data3_HS_OUT(mipi_dp_data3_HS_OUT),
  .mipi_dp_data3_LP_N_OE(mipi_dp_data3_LP_N_OE),
  .mipi_dp_data3_LP_N_OUT(mipi_dp_data3_LP_N_OUT),
  .mipi_dp_data3_LP_P_OE(mipi_dp_data3_LP_P_OE),
  .mipi_dp_data3_LP_P_OUT(mipi_dp_data3_LP_P_OUT),
  .mipi_dp_data3_RST(mipi_dp_data3_RST)
);

//=================================================================================
//hdmi tx ctrl 
//=================================================================================
wire                            video_hs;
wire                            video_vs;
wire                            video_de;
wire[7:0]                       video_r;
wire[7:0]                       video_g;
wire[7:0]                       video_b;

assign tmds_tx_data0_TX_OE = 1'b1;
assign tmds_tx_data1_TX_OE = 1'b1;
assign tmds_tx_data2_TX_OE = 1'b1;
assign tmds_tx_clk_TX_OE   = 1'b1;

assign tmds_tx_data0_TX_RST = 1'b0;
assign tmds_tx_data1_TX_RST = 1'b0;
assign tmds_tx_data2_TX_RST = 1'b0;
assign tmds_tx_clk_TX_RST   = 1'b0;

	  color_bar color_bar_m0(
	.clk(hdmi_tx_slow_clk),
	.rst(~vid_rst_n),
	.hs(video_hs),
	.vs(video_vs),
	.de(video_de),
	.rgb_r(video_r),
	.rgb_g(video_g),
	.rgb_b(video_b)
);

wire [9:0] tmds_data0;
wire [9:0] tmds_data1;
wire [9:0] tmds_data2;
wire [9:0] tmds_clk ;


dvi_encoder dvi_encoder_m0
(
	.pixelclk      		(hdmi_tx_slow_clk          ),// system clock
	.rst_p         		(~vid_rst_n      ),// reset
	.i_bdata      		(edge_b),
	.i_gdata     		  (edge_g),
	.i_rdata       		(edge_r),
	.i_hs         		(edge_hs),
	.i_vs         		(edge_vs),
	.i_de            	(edge_de),
  .video_format     (2'b00),
  .video_VIC        (7'd0),
	.audio_L			    (24'd0),
  .audio_R			    (24'd0),
  .audio_valid		  (1'b0),
  .audio_N                (20'd6144),
  .audio_CTS              (20'd140000),
  .audio_sample_frequency (4'd2),
  .audio_word_length      (4'b0010),

	.tmds_data0    		(tmds_data0),
  .tmds_data1    		(tmds_data1),
  .tmds_data2    		(tmds_data2),
  .tmds_clk      	  (tmds_clk  )
);
assign tmds_tx_clk_TX_DATA   = ~tmds_clk;
assign tmds_tx_data0_TX_DATA = ~tmds_data0;
assign tmds_tx_data1_TX_DATA = ~tmds_data1;
assign tmds_tx_data2_TX_DATA = ~tmds_data2;



endmodule
