// White Txxx on a black 96x28 rectangle in the top-right corner of either full-screen view.
// No framebuffer/ROM blocks are needed. RGB and timing receive one register.
module demo_threshold_osd #(
    parameter WIDTH = 1920, HEIGHT=1080, MAX_DIGITS=8
)(
    input wire clk,rst_n,
    input wire [10:0] threshold,input wire algorithm_sobel,
    input wire shape_enable,input wire [2:0] shape_status,
    input wire [11:0] circle_radius_px,rectangle_length_px,rectangle_width_px,
    input wire [11:0] circle_x,circle_y,rectangle_x,rectangle_y,
    input wire digits_enable,input wire [3:0] digit_status,digit_count,input wire [MAX_DIGITS*4-1:0] digit_values,
    input wire in_hs,in_vs,in_de,
    input wire [7:0] in_r,in_g,in_b,
    output reg out_hs,out_vs,out_de,
    output reg [7:0] out_r,out_g,out_b
);
    reg [15:0] x,y;
    reg de_d;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin x<=0;y<=0;de_d<=0;end
        else begin
            de_d<=in_de;
            if(in_vs) begin x<=0;y<=0;end
            else begin
                if(in_de) x<=x+1'b1; else x<=0;
                if(de_d && !in_de) y<=y+1'b1;
            end
        end
    end
    function [11:0] to_bcd;
        input [8:0] value;
        reg [11:0] bcd;
        integer i;
        begin
            bcd=0;
            for(i=8;i>=0;i=i-1) begin
                if(bcd[3:0]>=5) bcd[3:0]=bcd[3:0]+3;
                if(bcd[7:4]>=5) bcd[7:4]=bcd[7:4]+3;
                if(bcd[11:8]>=5) bcd[11:8]=bcd[11:8]+3;
                bcd={bcd[10:0],value[i]};
            end
            to_bcd=bcd;
        end
    endfunction
    reg [11:0] digits;
    reg [15:0] radius_bcd,length_bcd,width_bcd,decimal_work;
    reg [11:0] radius_hold,length_hold,width_hold,binary_work;
    reg [1:0] metric;reg [3:0] decimal_step;
    reg decimal_busy,vs_last,circle_show,rectangle_show,digits_show;
    reg scale_busy;reg [19:0] scale_binary;reg [11:0] scale_quotient;
    reg [8:0] scale_remainder;reg [4:0] scale_step;
    wire [9:0] scale_trial={scale_remainder,scale_binary[19]};
    wire scale_subtract=scale_trial>=444;
    wire [11:0] scale_next={scale_quotient[10:0],scale_subtract};
    reg [3:0] result_count,result_status;reg [MAX_DIGITS*4-1:0] result_digits;
    reg [15:0] decimal_adjusted;integer nibble;
    always @(*)begin
      decimal_adjusted=decimal_work;
      for(nibble=0;nibble<4;nibble=nibble+1)
        if(decimal_work[nibble*4+:4]>=5)decimal_adjusted[nibble*4+:4]=decimal_work[nibble*4+:4]+3;
    end
    wire [15:0] decimal_next={decimal_adjusted[14:0],binary_work[11]};
    // One serial decimal converter serves threshold and all three native-pixel
    // dimensions during vertical blank. The packet is sampled once per VS.
    always @(posedge clk or negedge rst_n)begin
      if(!rst_n)begin
        digits<=12'h008;radius_bcd<=0;length_bcd<=0;width_bcd<=0;decimal_work<=0;
        radius_hold<=0;length_hold<=0;width_hold<=0;binary_work<=0;metric<=0;decimal_step<=0;decimal_busy<=0;
        vs_last<=0;circle_show<=0;rectangle_show<=0;digits_show<=0;result_count<=0;result_status<=0;result_digits<=0;
        scale_busy<=0;scale_binary<=0;scale_quotient<=0;scale_remainder<=0;scale_step<=0;
      end else begin
        vs_last<=in_vs;
        if(in_vs && !vs_last)begin
          circle_show<=(shape_enable===1'b1) && (shape_status==3 || shape_status==5);
          rectangle_show<=(shape_enable===1'b1) && (shape_status==4 || shape_status==5);
          digits_show<=digits_enable===1'b1;result_status<=digit_status;
          result_count<=digit_count>MAX_DIGITS ? MAX_DIGITS:digit_count;result_digits<=digit_values;
          radius_hold<=circle_radius_px;length_hold<=rectangle_length_px;width_hold<=rectangle_width_px;
          binary_work<={1'b0,threshold};decimal_work<=0;metric<=0;decimal_step<=0;decimal_busy<=1;scale_busy<=0;
        end else if(scale_busy)begin
          scale_binary<=scale_binary<<1;scale_quotient<=scale_next;
          scale_remainder<=scale_subtract ? scale_trial-10'd444:scale_trial;
          if(scale_step==19)begin scale_busy<=0;binary_work<=scale_next;decimal_busy<=1;end
          else scale_step<=scale_step+1'b1;
        end else if(decimal_busy)begin
          binary_work<=binary_work<<1;decimal_work<=decimal_next;
          if(decimal_step==11)begin
            case(metric)0:digits<=decimal_next[11:0];1:radius_bcd<=decimal_next;2:length_bcd<=decimal_next;3:width_bcd<=decimal_next;endcase
            if(metric==3)decimal_busy<=0;
            else begin
              metric<=metric+1'b1;decimal_step<=0;decimal_work<=0;
              decimal_busy<=0;scale_busy<=1;scale_step<=0;scale_remainder<=0;scale_quotient<=0;
              // 25 mm / 444 px, rounded to one decimal place, shared serial divider.
              case(metric)0:scale_binary<=radius_hold*20'd250+20'd222;1:scale_binary<=length_hold*20'd250+20'd222;default:scale_binary<=width_hold*20'd250+20'd222;endcase
            end
          end else decimal_step<=decimal_step+1'b1;
        end
      end
    end

    function [34:0] font;
        input [4:0] symbol;
        begin
            case(symbol)
                0:font=35'b01110_10001_10011_10101_11001_10001_01110;
                1:font=35'b00100_01100_00100_00100_00100_00100_01110;
                2:font=35'b01110_10001_00001_00010_00100_01000_11111;
                3:font=35'b11110_00001_00001_01110_00001_00001_11110;
                4:font=35'b00010_00110_01010_10010_11111_00010_00010;
                5:font=35'b11111_10000_10000_11110_00001_00001_11110;
                6:font=35'b01110_10000_10000_11110_10001_10001_01110;
                7:font=35'b11111_00001_00010_00100_01000_01000_01000;
                8:font=35'b01110_10001_10001_01110_10001_10001_01110;
                9:font=35'b01110_10001_10001_01111_00001_00001_01110;
                11:font=35'b00000_00000_10001_01010_00100_01010_10001;
                12:font=35'b01111_10000_10000_10000_10000_10000_01111;
                13:font=35'b01110_10001_10001_11111_10001_10001_10001;
                14:font=35'b10001_11001_11001_10101_10011_10011_10001;
                15:font=35'b10001_10001_01010_00100_00100_00100_00100;
                16:font=35'b01111_10000_10000_01110_00001_00001_11110;
                17:font=35'b01110_10001_10001_10001_10001_10001_01110;
                18:font=35'b11110_10001_10001_11110_10001_10001_11110;
                19:font=35'b11111_10000_10000_11110_10000_10000_11111;
                20:font=35'b10000_10000_10000_10000_10000_10000_11111;
                21:font=35'b11110_10001_10001_11110_10100_10010_10001; // R
                22:font=35'b01110_00100_00100_00100_00100_00100_01110; // I
                23:font=35'b00000_00000_00000_00000_00000_00100_00100; // decimal
                24:font=35'b00000_00000_11010_10101_10101_10101_10101; // m
                25:font=35'b10001_10001_10001_10001_10001_10001_01110; // U
                26:font=35'b10001_11011_10101_10101_10001_10001_10001; // M
                27:font=35'b00000_00100_00100_00000_00100_00100_00000;
                28:font=35'b00000_00000_11111_00000_11111_00000_00000;
                29:font=35'b00000_00000_00000_11111_00000_00000_00000;
                30:font=35'b10001_10001_10001_10101_10101_10101_01010; // W
                default:font=35'b11111_00100_00100_00100_00100_00100_00100; // T
            endcase
        end
    endfunction
    wire threshold_overlay = in_de && x>=WIDTH-100 && x<WIDTH-4 && y>=8 && y<36;
    wire [6:0] offset=x-(WIDTH-100);
    reg [4:0] symbol;
    reg [4:0] char_x;
    always @(*) begin
        if(offset<24) begin symbol=4'd10; char_x=offset;end
        else if(offset<48) begin symbol=digits[11:8];char_x=offset-24;end
        else if(offset<72) begin symbol=digits[7:4];char_x=offset-48;end
        else begin symbol=digits[3:0];char_x=offset-72;end
    end
    wire left_overlay=in_de && x>=8 && x<224 && ((y>=8 && y<36) || (y>=40 && y<68));
    wire [7:0] left_offset=x-8;wire [3:0] cell_index=left_offset/24;
    reg [4:0] left_symbol;
    always @(*)begin
      left_symbol=31;
      if(y<36)case(cell_index)
        0:left_symbol=(WIDTH/1000)%10;1:left_symbol=(WIDTH/100)%10;
        2:left_symbol=(WIDTH/10)%10;3:left_symbol=WIDTH%10;4:left_symbol=11;
        5:left_symbol=(HEIGHT/1000)%10;6:left_symbol=(HEIGHT/100)%10;
        7:left_symbol=(HEIGHT/10)%10;8:left_symbol=HEIGHT%10;default:left_symbol=31;
      endcase
      else if(algorithm_sobel===1'b1)case(cell_index)
        0:left_symbol=16;1:left_symbol=17;2:left_symbol=18;3:left_symbol=19;4:left_symbol=20;default:left_symbol=31;
      endcase else case(cell_index)
        0:left_symbol=12;1:left_symbol=13;2,3:left_symbol=14;4:left_symbol=15;default:left_symbol=31;
      endcase
    end
    localparam C_MAX=WIDTH/2>264 ? WIDTH/2-260:8;
    localparam R_MAX=WIDTH/2>360 ? WIDTH/2-356:8;
    localparam DIGIT_WIDTH=(MAX_DIGITS+4)*24;
    localparam DIGIT_X=WIDTH>DIGIT_WIDTH+16 ? (WIDTH-DIGIT_WIDTH)/2:8;
    wire [11:0] circle_left=circle_x<8 ? 12'd8:circle_x>C_MAX ? C_MAX:circle_x;
    wire [11:0] rectangle_left=rectangle_x<8 ? 12'd8:rectangle_x>R_MAX ? R_MAX:rectangle_x;
    wire [11:0] circle_top=circle_y>=20 ? circle_y-18:circle_y+4;
    wire [11:0] rectangle_top=rectangle_y>=20 ? rectangle_y-18:rectangle_y+4;
    wire circle_text=in_de && circle_show && x>=circle_left && x<circle_left+256 && y>=circle_top && y<circle_top+14;
    wire rectangle_text=in_de && rectangle_show && x>=rectangle_left && x<rectangle_left+352 && y>=rectangle_top && y<rectangle_top+14;
    wire number_text=in_de && digits_show && x>=DIGIT_X && x<DIGIT_X+DIGIT_WIDTH && y>=8 && y<36;
    wire [11:0] shape_dx=x-(circle_text ? circle_left:rectangle_left);
    wire [4:0] shape_cell=shape_dx[8:4];
    wire [8:0] number_dx=x-DIGIT_X;
    wire [3:0] number_cell=number_dx/24;
    reg [4:0] shape_symbol,number_symbol;
    always @(*)begin
      shape_symbol=31;
      if(circle_text)case(shape_cell)
        0,3:shape_symbol=12;1:shape_symbol=22;2,7:shape_symbol=21;
        4:shape_symbol=20;5:shape_symbol=19;8:shape_symbol=28;
        9,10,11:shape_symbol={1'b0,radius_bcd[(12-shape_cell)*4+:4]};
        12:shape_symbol=23;13:shape_symbol={1'b0,radius_bcd[3:0]};14,15:shape_symbol=24;default:;
      endcase else case(shape_cell)
        0:shape_symbol=21;1:shape_symbol=19;2:shape_symbol=12;3:shape_symbol=10;
        5:shape_symbol=20;6,14:shape_symbol=28;13:shape_symbol=30;
        7,8,9:shape_symbol={1'b0,length_bcd[(10-shape_cell)*4+:4]};10:shape_symbol=23;11:shape_symbol={1'b0,length_bcd[3:0]};
        15,16,17:shape_symbol={1'b0,width_bcd[(18-shape_cell)*4+:4]};18:shape_symbol=23;19:shape_symbol={1'b0,width_bcd[3:0]};
        20,21:shape_symbol=24;default:;
      endcase
      number_symbol=31;
      case(number_cell)0:number_symbol=14;1:number_symbol=25;2:number_symbol=26;3:number_symbol=27;default:begin
        if(result_status==2 && number_cell<4+result_count)number_symbol={1'b0,result_digits[(number_cell-4)*4+:4]};
        else if(result_status!=2 && number_cell<8)number_symbol=29;
      end endcase
    end
    wire legacy_text=threshold_overlay || left_overlay;
    wire small_text=!legacy_text && !number_text && (circle_text || rectangle_text);
    wire [4:0] draw_symbol=legacy_text ? (left_overlay ? left_symbol:symbol):number_text ? number_symbol:shape_symbol;
    wire [4:0] draw_x=left_overlay ? left_offset-cell_index*24:char_x;
    wire [2:0] col=small_text ? shape_dx[3:1]:number_text && !legacy_text ? ((number_dx-number_cell*24)>>2):draw_x[4:2];
    wire [2:0] row=small_text ? ((y-(circle_text ? circle_top:rectangle_top))>>1):
        ((left_overlay && y>=40 ? y-40:y-8)>>2);
    reg [4:0] symbol_d;reg [2:0] col_d,row_d;reg overlay_d;reg h1,v1,d1;reg [23:0] rgb1,ink_color;
    always @(posedge clk or negedge rst_n)begin
      if(!rst_n)begin symbol_d<=31;col_d<=0;row_d<=0;overlay_d<=0;h1<=0;v1<=0;d1<=0;rgb1<=0;ink_color<=24'hffffff;end
      else begin symbol_d<=draw_symbol;col_d<=col;row_d<=row;overlay_d<=legacy_text || number_text || circle_text || rectangle_text;h1<=in_hs;v1<=in_vs;d1<=in_de;rgb1<={in_r,in_g,in_b};ink_color<=legacy_text ? 24'hffffff:number_text ? 24'hffe040:circle_text ? 24'h00ff40:24'hffd000;end
    end
    wire [34:0] glyph=symbol_d==31 ? 0:font(symbol_d);
    wire lit = col_d<5 && glyph[(6-row_d)*5+(4-col_d)];
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin out_hs<=0;out_vs<=0;out_de<=0;out_r<=0;out_g<=0;out_b<=0;end
        else begin
            out_hs<=h1;out_vs<=v1;out_de<=d1;
            if(overlay_d) begin {out_r,out_g,out_b}<=lit ? ink_color:24'd0;end
            else begin {out_r,out_g,out_b}<=rgb1;end
        end
    end
endmodule
