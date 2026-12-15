// SW2 moves once per debounced press; SW3 confirms the highlighted entry.
// Pages: 0 main,1 threshold,2 replay,3 original,4 frame reader,5 recognition,7 shape results.
module menu_control #(parameter DEBOUNCE_MAX=22'd1399999)(
 input wire clk,rst_n,key_down_n,key_ok_n,recognition_busy,
 output reg [3:0] page,output reg [2:0] cursor,
 output wire [1:0] recognition_mode,
 output reg algorithm_sobel,ocr_enable,ocr_request_toggle,
 output reg [1:0] playback_speed,output reg playback_reverse,
 output reg feedback,action_valid,
 output reg [3:0] action_id
);
 (* async_reg="true" *) reg [2:0] reset_release;
 always @(posedge clk or negedge rst_n)
   if(!rst_n) reset_release<=0;else reset_release<={reset_release[1:0],1'b1};
 wire reset_n=reset_release[2];
 wire down_press,ok_press;
 key_debounce #(.CNT_MAX(DEBOUNCE_MAX)) u_down(.clk(clk),.rst_n(reset_n),.key_in(key_down_n),.key_press(down_press));
 key_debounce #(.CNT_MAX(DEBOUNCE_MAX)) u_ok(.clk(clk),.rst_n(reset_n),.key_in(key_ok_n),.key_press(ok_press));
 reg [2:0] parent_cursor;reg [3:0] compare_parent;
 assign recognition_mode=page==13 ? 2'd1:page==14 ? 2'd2:2'd0;
 wire [2:0] last_row=(page==0 || page==9) ? 3'd6:page==2 ? 3'd4:page==5 ? 3'd3:page==13 ? 3'd1:3'd2;
 always @(posedge clk or negedge reset_n) begin
   if(!reset_n) begin playback_speed<=0;playback_reverse<=0;algorithm_sobel<=0;ocr_enable<=0;ocr_request_toggle<=0;page<=0;cursor<=0;parent_cursor<=0;compare_parent<=2;feedback<=0;action_valid<=0;action_id<=0;end
   else begin
     action_valid<=0;
     if(ok_press) begin
       feedback<=0;
       case(page)
         0: if(cursor==0 || cursor==1 || cursor==4 || cursor==5 || cursor==6) begin
              parent_cursor<=cursor;page<=cursor==6 ? 4'd11:cursor==0 ? 4'd1:cursor==1 ? 4'd3:cursor==5 ? 4'd5:4'd2;cursor<=0;
            end else begin
              feedback<=1;action_valid<=1;action_id<=cursor;
            end
         11:if(cursor==2)begin page<=0;cursor<=6;end
            else begin algorithm_sobel<=cursor==1;feedback<=1;action_valid<=1;action_id<=2;end
         12:case(cursor)
              0:begin action_valid<=1;action_id<=8;ocr_enable<=1;ocr_request_toggle<=!ocr_request_toggle;feedback<=1;end
              1:begin ocr_enable<=0;page<=2;cursor<=3;action_valid<=1;action_id<=14;end
              default:begin ocr_enable<=0;page<=0;cursor<=4;action_valid<=1;action_id<=14;end
            endcase
         2: case(cursor)
              0:begin action_valid<=1;action_id<=6;feedback<=1;end
              1:begin page<=8;cursor<=0;end
              2:begin page<=10;cursor<=0;compare_parent<=2;action_valid<=1;action_id<=7;feedback<=1;end
              3:begin page<=12;cursor<=0;action_valid<=1;action_id<=8;ocr_enable<=1;ocr_request_toggle<=!ocr_request_toggle;feedback<=1;end
              default:begin page<=0;cursor<=parent_cursor;action_valid<=1;action_id<=14;end
            endcase
         8:case(cursor)
              0:begin page<=4;cursor<=0;action_valid<=1;action_id<=10;feedback<=1;end
              1:begin page<=9;cursor<=0;playback_speed<=0;playback_reverse<=0;action_valid<=1;action_id<=13;feedback<=1;end
              default:begin page<=2;cursor<=1;end
            endcase
         4:if(cursor==2)begin page<=8;cursor<=0;end
           else begin action_valid<=1;action_id<=cursor==0 ? 4'd11:4'd12;feedback<=1;end
         9:case(cursor)
              0:begin action_valid<=1;action_id<=0;feedback<=1;end
              1:begin page<=10;cursor<=0;compare_parent<=9;action_valid<=1;action_id<=7;feedback<=1;end
              2:begin playback_speed<=1;feedback<=1;end
              3:begin playback_speed<=2;feedback<=1;end
              4:begin playback_reverse<=!playback_reverse;feedback<=1;end
              5:begin playback_speed<=0;playback_reverse<=0;feedback<=1;end
              default:begin page<=8;cursor<=1;end
            endcase
         10:if(cursor==2)begin page<=compare_parent;cursor<=compare_parent==9 ? 3'd1:3'd2;end
            else begin action_valid<=1;action_id<=cursor==0 ? 4'd11:4'd12;feedback<=1;end
         5:case(cursor)
              0:begin page<=7;cursor<=0;feedback<=1;action_valid<=1;action_id<=15;end
              1:begin page<=13;cursor<=0;ocr_enable<=0;action_valid<=1;action_id<=14;end
              2:begin page<=14;cursor<=0;ocr_enable<=1;ocr_request_toggle<=!ocr_request_toggle;action_valid<=1;action_id<=14;end
              default:begin page<=0;cursor<=parent_cursor;end
            endcase
         13:begin page<=cursor==0 ? 4'd5:4'd0;cursor<=cursor==0 ? 3'd1:3'd5;end
         14:case(cursor)
              0:begin
                feedback<=1;
                if(!(recognition_busy===1'b1))begin ocr_enable<=1;ocr_request_toggle<=!ocr_request_toggle;end
              end
              1:begin ocr_enable<=0;page<=5;cursor<=2;end
              default:begin ocr_enable<=0;page<=0;cursor<=5;end
            endcase
         7: case(cursor)
              0:begin feedback<=1;action_valid<=1;action_id<=15;end
              1:begin page<=5;cursor<=0;end
              default:begin page<=0;cursor<=5;end
            endcase
         default: if(cursor==2) begin page<=0;cursor<=parent_cursor;end
                  else begin
                    feedback<=1;action_valid<=1;
                    action_id<=page==1 ? (cursor==0 ? 4'd4:4'd5):(cursor==0 ? 4'd1:4'd9);
                  end
       endcase
     end else if(down_press) begin
       feedback<=0;cursor<=cursor==last_row ? 3'd0:cursor+1'b1;
     end
   end
 end
endmodule
