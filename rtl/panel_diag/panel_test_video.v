module panel_test_video(
    input wire clk,rst_n,enable_data,
    output reg hs,vs,de,
    output reg [47:0] rgb_pair
);
    reg [11:0] h,v;
    reg frame_data_enable;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) frame_data_enable<=0;
        else if(!enable_data) frame_data_enable<=0;
        else if(h==0 && v==0) frame_data_enable<=1;
    end
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin h<=0;v<=0;end
        else if(h==1065) begin h<=0;v<=v==1121 ? 12'd0:v+1'b1;end
        else h<=h+1'b1;
    end
    wire active=h>=46 && h<1006 && v>=22 && v<1102;
    wire [11:0] x=(h-46)<<1,y=v-22;
    reg [23:0] color;
    always @(*) begin
        if(x<240) color=24'hffffff;
        else if(x<480) color=24'hffff00;
        else if(x<720) color=24'h00ffff;
        else if(x<960) color=24'h00ff00;
        else if(x<1200) color=24'hff00ff;
        else if(x<1440) color=24'hff0000;
        else if(x<1680) color=24'h0000ff;
        else color=0;
        if(x<8 || x>=1912 || y<8 || y>=1072) color=24'hff0000;
    end
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin hs<=1;vs<=1;de<=0;rgb_pair<=0;end
        else begin
            // Keep HS/VS running during configuration to avoid a dependency
            // between vertical-blank command delivery and video enable.
            hs<=!(h<2);vs<=!(v<2);de<=active && frame_data_enable;
            rgb_pair<=active && frame_data_enable ? {color,color}:48'd0;
        end
    end
endmodule
