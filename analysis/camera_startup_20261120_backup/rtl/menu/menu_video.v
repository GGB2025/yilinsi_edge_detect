`include "shape_measure_mm.v"
// 1920x1080 RGB888 menu raster, two adjacent pixels per input clock.
// The raster runs without camera/DDR activity. Font ROM is 16x16, scaled 4x.
module menu_video #(
    parameter H_ACTIVE=1920,V_ACTIVE=1080, MAX_DIGITS=8,
    parameter H_SYNC=4,H_BACK=88,H_FRONT=120,
    parameter V_SYNC=2,V_BACK=20,V_FRONT=20
)(
    input wire clk,rst_n,
    input wire [3:0] page,
    input wire [3:0] ocr_status,ocr_count,input wire [MAX_DIGITS*4-1:0] ocr_digits,input wire [8:0] ocr_frame,ocr_progress,
    input wire [3:0] clip_status,clip_seconds,input wire [8:0] clip_count,clip_selected,input wire clip_paused,
    input wire [2:0] shape_status,
    input wire [11:0] shape_circle_radius_px,shape_rectangle_length_px,shape_rectangle_width_px,
    input wire [3:0] replay_status,replay_count,
    input wire [2:0] replay_selected,
    input wire [2:0] cursor,
    input wire feedback,
    input wire [3:0] action_id,
    output reg hs,vs,de,
    output reg [47:0] rgb_pair
);
    localparam H_TOTAL=(H_ACTIVE+H_SYNC+H_BACK+H_FRONT)/2;
    localparam H_START=(H_SYNC+H_BACK)/2;
    localparam V_TOTAL=V_ACTIVE+V_SYNC+V_BACK+V_FRONT;
    reg [11:0] hcount,vcount;
    reg [3:0] show_ocr_status,show_ocr_count;reg [MAX_DIGITS*4-1:0] show_ocr_digits;reg [8:0] show_ocr_frame,show_ocr_progress;reg [11:0] ocr_frame_bcd;
    reg [3:0] show_page,show_clip_status,show_clip_seconds;reg [8:0] show_clip_count,show_clip_selected;reg show_clip_paused;reg [2:0] show_shape_status;
    reg [11:0] show_circle_radius_px,show_rectangle_length_px,show_rectangle_width_px;
    reg [3:0] show_replay_status,show_replay_count,show_replay_selected;
    reg [2:0] show_cursor;
    reg show_feedback;
    reg [3:0] show_action_id;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            show_ocr_status<=0;show_ocr_count<=0;show_ocr_digits<=0;show_ocr_frame<=0;show_ocr_progress<=0;ocr_frame_bcd<=0;hcount<=0;vcount<=0;show_clip_status<=0;show_clip_seconds<=0;show_clip_count<=0;show_clip_selected<=0;show_clip_paused<=1;show_page<=0;show_shape_status<=0;show_circle_radius_px<=0;show_rectangle_length_px<=0;show_rectangle_width_px<=0;
            show_cursor<=0;show_feedback<=0;show_action_id<=0;show_replay_status<=0;show_replay_count<=0;show_replay_selected<=0;
        end
        else begin
            if(hcount==H_TOTAL-1) begin
                hcount<=0;vcount<=vcount==V_TOTAL-1 ? 12'd0 : vcount+1'b1;
            end else hcount<=hcount+1'b1;
            if(hcount==0 && vcount==0) begin
                show_ocr_status<=ocr_status;show_ocr_count<=ocr_count;show_ocr_digits<=ocr_digits;show_ocr_frame<=ocr_frame;show_ocr_progress<=ocr_progress;ocr_frame_bcd<={4'((ocr_frame+1)/100),4'(((ocr_frame+1)/10)%10),4'((ocr_frame+1)%10)};show_clip_status<=clip_status;show_clip_seconds<=clip_seconds;show_clip_count<=clip_count;show_clip_selected<=clip_count==0 ? 9'd0:clip_selected+1'b1;show_clip_paused<=clip_paused;show_page<=page;show_shape_status<=shape_status;show_circle_radius_px<=shape_circle_radius_px;
                show_rectangle_length_px<=shape_rectangle_length_px;show_rectangle_width_px<=shape_rectangle_width_px;
                show_cursor<=cursor;show_feedback<=feedback;show_action_id<=action_id;show_replay_status<=replay_status;show_replay_count<=replay_count;show_replay_selected<=replay_count==0 ? 4'd0:{1'b0,replay_selected}+1'b1;
            end
        end
    end
    wire measure_busy,measure_done;
    wire [23:0] radius_mm10,circle_area_mm10,circle_perimeter_mm10;
    wire [23:0] rectangle_length_mm10,rectangle_width_mm10,rectangle_area_mm10,rectangle_perimeter_mm10;
    // User calibration: a 25 mm radius was recognized as 444 pixels.
    shape_measure_mm #(.REF_MM(25),.REF_PX(444)) u_measure_mm(
      .clk(clk),.rst_n(rst_n),.start(hcount==1 && vcount==0),
      .radius_px(show_circle_radius_px),.length_px(show_rectangle_length_px),.width_px(show_rectangle_width_px),
      .busy(measure_busy),.done(measure_done),.radius_mm10(radius_mm10),.circle_area_mm10(circle_area_mm10),
      .circle_perimeter_mm10(circle_perimeter_mm10),.length_mm10(rectangle_length_mm10),.width_mm10(rectangle_width_mm10),
      .rectangle_area_mm10(rectangle_area_mm10),.rectangle_perimeter_mm10(rectangle_perimeter_mm10));
    reg [15:0] radius_bcd,rectangle_length_bcd,rectangle_width_bcd;
    reg [27:0] circle_area_bcd,rectangle_area_bcd;
    reg [19:0] circle_perimeter_bcd,rectangle_perimeter_bcd;
    reg [11:0] clip_count_bcd,clip_selected_bcd;reg [7:0] clip_seconds_bcd;
    reg [23:0] convert_value;reg [3:0] convert_metric;reg [2:0] convert_position;reg convert_load,convert_busy;
    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            radius_bcd<=0;circle_area_bcd<=0;circle_perimeter_bcd<=0;rectangle_length_bcd<=0;rectangle_width_bcd<=0;
            clip_count_bcd<=0;clip_selected_bcd<=0;clip_seconds_bcd<=0;rectangle_area_bcd<=0;rectangle_perimeter_bcd<=0;convert_value<=0;convert_metric<=0;convert_position<=0;convert_load<=0;convert_busy<=0;
        end else if(measure_done)begin
            radius_bcd<=0;circle_area_bcd<=0;circle_perimeter_bcd<=0;rectangle_length_bcd<=0;rectangle_width_bcd<=0;
            clip_count_bcd<=0;clip_selected_bcd<=0;clip_seconds_bcd<=0;rectangle_area_bcd<=0;rectangle_perimeter_bcd<=0;convert_metric<=0;convert_position<=0;convert_load<=1;convert_busy<=1;
        end else if(convert_load)begin
            case(convert_metric)
                0:convert_value<=radius_mm10;1:convert_value<=circle_area_mm10;2:convert_value<=circle_perimeter_mm10;
                3:convert_value<=rectangle_length_mm10;4:convert_value<=rectangle_width_mm10;
                5:convert_value<=rectangle_area_mm10;6:convert_value<=rectangle_perimeter_mm10;7:convert_value<=0;8:convert_value<={15'd0,show_clip_count};9:convert_value<={15'd0,show_clip_selected};default:convert_value<={20'd0,show_clip_seconds};
            endcase
            convert_load<=0;
        end else if(convert_busy)begin
            case(convert_metric)
                0:radius_bcd[convert_position*4 +:4]<=convert_value%10;
                1:circle_area_bcd[convert_position*4 +:4]<=convert_value%10;
                2:circle_perimeter_bcd[convert_position*4 +:4]<=convert_value%10;
                3:rectangle_length_bcd[convert_position*4 +:4]<=convert_value%10;
                4:rectangle_width_bcd[convert_position*4 +:4]<=convert_value%10;
                5:rectangle_area_bcd[convert_position*4 +:4]<=convert_value%10;
                6:rectangle_perimeter_bcd[convert_position*4 +:4]<=convert_value%10;
                7:;8:clip_count_bcd[convert_position*4 +:4]<=convert_value%10;9:clip_selected_bcd[convert_position*4 +:4]<=convert_value%10;default:clip_seconds_bcd[convert_position*4 +:4]<=convert_value%10;
            endcase
            if(((convert_metric==0 || convert_metric==3 || convert_metric==4) && convert_position==3) ||
               ((convert_metric==1 || convert_metric==5) && convert_position==6) ||
               ((convert_metric==2 || convert_metric==6) && convert_position==4) || (convert_metric>=7 && convert_metric<=9 && convert_position==2) || (convert_metric==10 && convert_position==1))begin
                if(convert_metric==10)convert_busy<=0;
                else begin convert_metric<=convert_metric+1'b1;convert_position<=0;convert_load<=1;end
            end else begin convert_value<=convert_value/10;convert_position<=convert_position+1'b1;end
        end
    end
    wire active=rst_n && hcount>=H_START && hcount<H_START+H_ACTIVE/2 && vcount>=V_SYNC+V_BACK && vcount<V_SYNC+V_BACK+V_ACTIVE;
    wire [11:0] px=(hcount-H_START)<<1;
    wire [11:0] py=vcount-(V_SYNC+V_BACK);
    wire [7:0] row_pitch=(show_page==0 || show_page==9) ? 108:128;
    reg [2:0] row_index;integer ri;
    always @(*)begin row_index=0;for(ri=1;ri<7;ri=ri+1)if(py>=200+ri*row_pitch)row_index=ri;end
    wire [6:0] row_offset=py-200-row_index*row_pitch;
    wire row_valid=py>=200 && py<968 && row_index<((show_page==0 || show_page==9) ? 7:show_page==2 ? 5:show_page==5 ? 4:show_page==13 ? 2:3) && row_offset<104;
    wire selected=row_valid && row_index==show_cursor;
    function [23:0] background;
        input [11:0] x,y;
        begin
            background=24'h0b1220;
            if(y<196) background=24'h101d32;
            if(y>=190 && y<194 && x>=224 && x<1696) background=24'h24bdd1;
            if(row_valid && x>=256 && x<1664) background=selected ? 24'h137f91:24'h192a42;
            if(selected && x>=208 && x<232 && y>=200+row_index*row_pitch+28 && y<200+row_index*row_pitch+76 &&
               ((y>200+row_index*row_pitch+52 ? y-(200+row_index*row_pitch+52):(200+row_index*row_pitch+52)-y) <= 232-x))
                background=24'hffc857;
        end
    endfunction
    reg text_on;
    reg [6:0] line_id;
    reg [11:0] text_x,text_y;
    reg [23:0] text_color;
    always @(*) begin
        text_on=0;line_id=0;text_x=224;text_y=96;text_color=24'hffffff;
        if(py>=96 && py<160 && px>=224) begin
            text_on=1;line_id=show_page==13 ? 70:show_page==11 ? 59:(show_page==12 || show_page==14) ? 63:show_page==0 ? 0:show_page==1 ? 1:show_page==3 ? 3:show_page==4 ? 23:show_page==9 ? 56:show_page==10 ? 10:show_page==5 ? 13:show_page==7 ? 39:2;
        end else if(row_valid && row_offset>=20 && row_offset<84 && px>=288) begin
            text_on=1;text_x=288;text_y=200+row_index*row_pitch+20;
            if(show_page==0) begin
                case(row_index) 0:line_id=1;1:line_id=3;2:line_id=4;3:line_id=5;4:line_id=2;5:line_id=13;default:line_id=59;endcase
            end else if(show_page==11)begin
                case(row_index)0:line_id=60;1:line_id=61;default:line_id=8;endcase
            end else if(show_page==12)begin
                case(row_index)0:line_id=69;1:line_id=22;default:line_id=8;endcase
            end else if(show_page==1) begin
                case(row_index) 0:line_id=6;1:line_id=7;default:line_id=8;endcase
            end else if(show_page==3) begin
                case(row_index) 0:line_id=16;1:line_id=17;default:line_id=8;endcase
            end else if(show_page==5) begin
                case(row_index) 0:line_id=39;1:line_id=70;2:line_id=63;default:line_id=8;endcase
            end else if(show_page==13)begin
                case(row_index)0:line_id=71;default:line_id=8;endcase
            end else if(show_page==14)begin
                case(row_index)0:line_id=69;1:line_id=71;default:line_id=8;endcase
            end else if(show_page==7) begin
                case(row_index)0:line_id=41;1:line_id=40;default:line_id=8;endcase
            end else if(show_page==2) begin
                case(row_index) 0:line_id=18;1:line_id=2;2:line_id=10;3:line_id=62;default:line_id=8;endcase
            end else if(show_page==8)begin
                case(row_index)0:line_id=23;1:line_id=56;default:line_id=22;endcase
            end else if(show_page==9)begin
                case(row_index)0:line_id=9;1:line_id=10;2:line_id=72;3:line_id=73;4:line_id=74;5:line_id=75;default:line_id=22;endcase
            end else begin
                case(row_index) 0:line_id=20;1:line_id=21;default:line_id=22;endcase
            end
        end else if((show_page==12 || show_page==14) && py>=652 && py<716 && px>=288)begin
            text_on=1;text_x=288;text_y=652;line_id=show_ocr_status==1 ? 64:show_ocr_status==2 ? 66:65;
        end else if((show_page==12 || show_page==14) && py>=744 && py<808 && px>=288)begin
            text_on=1;text_x=288;text_y=744;line_id=68;
        end else if(show_page==12 && (show_ocr_status==1 || show_ocr_status==2) && py>=824 && py<888 && px>=288)begin
            text_on=1;text_x=288;text_y=824;line_id=67;
        end else if(show_page==7 && py>=652 && py<716 && px>=288)begin
            text_on=1;text_x=288;text_y=652;text_color=24'hffc857;
            case(show_shape_status)
                0:line_id=42;1:line_id=43;2:line_id=44;3:line_id=45;
                4:line_id=46;5:line_id=47;6:line_id=48;default:line_id=49;
            endcase
        end else if(show_page==7 && (show_shape_status==3 || show_shape_status==5) && py>=720 && py<784 && px>=224)begin
            text_on=1;line_id=50;text_x=224;text_y=720;text_color=24'h9de7ff;
        end else if(show_page==7 && (show_shape_status==3 || show_shape_status==5) && py>=788 && py<852 && px>=224)begin
            text_on=1;line_id=51;text_x=224;text_y=788;text_color=24'h9de7ff;
        end else if(show_page==7 && show_shape_status==5 && py>=856 && py<920 && px>=224)begin
            text_on=1;line_id=52;text_x=224;text_y=856;text_color=24'hb7f5b1;
        end else if(show_page==7 && show_shape_status==5 && py>=924 && py<988 && px>=224)begin
            text_on=1;line_id=53;text_x=224;text_y=924;text_color=24'hb7f5b1;
        end else if(show_page==7 && show_shape_status==4 && py>=720 && py<784 && px>=224)begin
            text_on=1;line_id=52;text_x=224;text_y=720;text_color=24'hb7f5b1;
        end else if(show_page==7 && show_shape_status==4 && py>=788 && py<852 && px>=224)begin
            text_on=1;line_id=53;text_x=224;text_y=788;text_color=24'hb7f5b1;
        end else if((show_page==2 || show_page==4 || show_page==8 || show_page==10) && py>=824 && py<888 && px>=288) begin
            text_on=1;line_id=34;text_x=288;text_y=824;text_color=24'h9db3ce;
        end else if((show_page==2 || show_page==4 || show_page==8 || show_page==10) && py>=744 && py<808 && px>=288)begin
            text_on=1;line_id=33;text_x=288;text_y=744;text_color=24'h9db3ce;
        end else if((show_page==2 || show_page==4 || show_page==8 || show_page==10) && py>=936 && py<1000 && px>=224)begin
            text_on=1;text_y=936;text_color=24'hffc857;
            case(show_clip_status)
             1:line_id=24;2:line_id=25;3:line_id=26;4:line_id=27;5:line_id=28;6:line_id=29;
             7:line_id=30;8:line_id=31;9:line_id=32;10:line_id=58;11:line_id=57;default:line_id=18;
            endcase
        end else if(py>=944 && py<992 && px>=224 && show_feedback && show_page!=7 && show_page!=9)begin
            text_on=1;line_id=(show_action_id==4 || show_action_id==5) ? 14:15;text_y=936;text_color=24'hffc857;
        end else if(py>=1000 && py<1064 && px>=224) begin
            text_on=1;line_id=11;text_y=1000;text_color=24'h9db3ce;
        end
    end
    `include "menu_text.vh"
    wire [4:0] char_col=(px-text_x)>>6;
    wire [3:0] font_row=(py-text_y)>>2;
    wire [3:0] font_col=(px-text_x)>>2;
    wire [7:0] glyph_id=text_char(line_id,char_col);
    // Original128 glyphs retain their exact low16-bit rows. The previously
    // unused high4 RAM bits hold up to32 additional glyphs, four columns/word.
    reg [19:0] font_rom[0:2047];
    initial $readmemh("rtl/menu/menu_font.mem",font_rom);
    reg [19:0] glyph_bits;
    reg [4:0] column_d;
    reg [23:0] base0_d,base1_d,text_color_d;
    reg text_d,hs_d,vs_d,de_d;
    always @(posedge clk) begin
        glyph_bits<=font_rom[glyph_id[7] ? {glyph_id[4:0],font_row,font_col[3:2]}:{glyph_id[6:0],font_row}];
        column_d<=glyph_id[7] ? 5'd19-{3'd0,font_col[1:0]}:5'd15-{1'b0,font_col};
        base0_d<=background(px,py);base1_d<=background(px+1'b1,py);
        text_d<=text_on;text_color_d<=text_color;
    end
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin hs_d<=0;vs_d<=0;de_d<=0;hs<=0;vs<=0;de<=0;rgb_pair<=0;end
        else begin
            hs_d<=hcount<H_SYNC/2;vs_d<=vcount<V_SYNC;de_d<=active;
            hs<=hs_d;vs<=vs_d;de<=de_d;
            if(!de_d) rgb_pair<=0;
            else if(text_d && glyph_bits[column_d]) rgb_pair<={text_color_d,text_color_d};
            else rgb_pair<={base0_d,base1_d};
        end
    end
endmodule
