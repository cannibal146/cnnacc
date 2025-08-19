`timescale 1ns / 1ps

module cnn_unit_8 (
    input wire           aclk,
    input wire           aresetn,

    // AXI write address channel
    input  wire          axiOut_2_awvalid,
    output reg           axiOut_2_awready,
    input  wire [31:0]   axiOut_2_awaddr,
    input  wire [4:0]    axiOut_2_awid,
    input  wire [7:0]    axiOut_2_awlen,
    input  wire [2:0]    axiOut_2_awsize,
    input  wire [1:0]    axiOut_2_awburst,
    input  wire [0:0]    axiOut_2_awlock,
    input  wire [3:0]    axiOut_2_awcache,
    input  wire [2:0]    axiOut_2_awprot,

    // AXI write data channel
    input  wire          axiOut_2_wvalid,
    output reg           axiOut_2_wready,
    input  wire [31:0]   axiOut_2_wdata,
    input  wire [3:0]    axiOut_2_wstrb,
    input  wire          axiOut_2_wlast,

    // AXI write response channel
    output reg           axiOut_2_bvalid,
    input  wire          axiOut_2_bready,
    output reg  [4:0]    axiOut_2_bid,
    output reg  [1:0]    axiOut_2_bresp,

    // AXI read address channel
    input  wire          axiOut_2_arvalid,
    output reg           axiOut_2_arready,
    input  wire [31:0]   axiOut_2_araddr,
    input  wire [4:0]    axiOut_2_arid,
    input  wire [7:0]    axiOut_2_arlen,
    input  wire [2:0]    axiOut_2_arsize,
    input  wire [1:0]    axiOut_2_arburst,
    input  wire [0:0]    axiOut_2_arlock,
    input  wire [3:0]    axiOut_2_arcache,
    input  wire [2:0]    axiOut_2_arprot,

    // AXI read data channel
    output reg           axiOut_2_rvalid,
    input  wire          axiOut_2_rready,
    output reg  [31:0]   axiOut_2_rdata,
    output reg  [4:0]    axiOut_2_rid,
    output reg  [1:0]    axiOut_2_rresp,
    output reg           axiOut_2_rlast
);

    // === 地址空间宏定义 ===
    localparam IMG_BASE  = 32'h1f10_0000; // 图像缓存区域 (28x28 = 784B)
    localparam IMG_END   = IMG_BASE + 32'h00000310;
    localparam CONV_BASE = 32'h1f10_0400; // 卷积输出区域 (26x26 = 676B)
    localparam CONV_END  = CONV_BASE + 32'h000002A4;
    localparam POOL_BASE = 32'h1f10_0700; // 池化输出区域 (13x13 = 169B)
    localparam POOL_END  = POOL_BASE + 32'h000000A9;
    localparam FC_BASE = 32'h1f10_0800; // 全链接输出区域 (10x4 = 40B)
    localparam FC_END  = FC_BASE + 32'h00000028;
    localparam KER_BASE  = 32'h1f10_f100; // 卷积核配置区域
    localparam KER_END  = KER_BASE + 32'h0000002c;
    localparam CTRL_BASE = 32'h1f10_f200; // 控制寄存器区域
    localparam CTRL_END  = CTRL_BASE + 32'h00000020;

    // === 控制寄存器 ===
    reg conv_start_reg, pool_start_reg, fc_start_reg;     // 启动信号
    reg [3:0] shift_bits_reg;               // 右移截位位数
    reg conv_done_reg, pool_done_reg;       // 完成标志信号

    // === 数据缓存 ===
    reg [7:0] img_buf [0:783];         // 28x28 输入图像缓存 (784字节)
    reg [7:0] conv_buf [0:675];        // 26x26 卷积结果缓存 (676字节)
    reg [7:0] pool_buf [0:168];        // 13x13 卷积结果缓存 (169字节)
    reg [31:0] fc_buf [0:9];           // 10 全链接结果缓存 (40字节)

    // === 卷积核系数缓存 ===
    reg signed [7:0] kernel [0:8];         // 3x3 权重，共9个8位有符号数
    reg signed [7:0] coef [0:9];         // 全链接系数，共10个8位有符号数

    // === AXI 通道寄存器 ===
    reg [31:0] awaddr_reg;
    reg [4:0]  awid_reg;
    reg        aw_en;
    reg [31:0] awdata_reg;

    reg [31:0] araddr_reg;
    reg [4:0]  arid_reg;
    reg        ar_en;

    // === 地址偏移计算 ===
    // 写通道图像偏移 (10位, 0-783)
    wire [9:0] wimg_addr_offset = awaddr_reg[9:0];
    // 写通道卷积偏移 (10位, 0-675)
    wire [9:0] wconv_addr_offset = awaddr_reg[9:0];
    // 写通道池化偏移 (8位, 0-168)
    wire [7:0] wpool_addr_offset = awaddr_reg[7:0];
    // 读通道图像偏移 (10位, 0-783)
    wire [9:0] rimg_addr_offset = araddr_reg[9:0];
    // 读通道卷积偏移 (10位, 0-675)
    wire [9:0] rconv_addr_offset = araddr_reg[9:0];
    // 读通道池化偏移 (8位, 0-168)
    wire [7:0] rpool_addr_offset = araddr_reg[7:0];

    // === AXI 写通道时序逻辑 ===
    always @(posedge aclk) begin
        if (!aresetn) begin
            axiOut_2_awready <= 0;
            axiOut_2_wready <= 0;
            axiOut_2_bvalid <= 0;
            axiOut_2_bresp <= 2'b00;
            aw_en <= 1;
            conv_start_reg <= 0;
            pool_start_reg <= 0;
            fc_start_reg <= 0;
            shift_bits_reg <= 0;
            awdata_reg <= 0;
        end else begin
            // AW通道处理
            if (!axiOut_2_awready && axiOut_2_awvalid && aw_en) begin
                axiOut_2_awready <= 1;
                awaddr_reg <= axiOut_2_awaddr;
                awid_reg <= axiOut_2_awid;
                awdata_reg <= axiOut_2_wdata;
                aw_en <= 0;
            end 
            // else if (axiOut_2_wready && axiOut_2_wvalid) begin
            //     axiOut_2_awready <= 0;
            // end

            // W通道处理
            if (!axiOut_2_wready && axiOut_2_wvalid) begin
                axiOut_2_wready <= 1;
            end
            else if (axiOut_2_wready && axiOut_2_wvalid) begin
                axiOut_2_awready <= 0;
                
                // 图像数据写入
                if (awaddr_reg >= IMG_BASE && awaddr_reg < IMG_END) begin
                    if (wimg_addr_offset < 784) begin
                        img_buf[wimg_addr_offset    ] <= awdata_reg[ 7: 0];
                        img_buf[wimg_addr_offset + 1] <= awdata_reg[15: 8];
                        img_buf[wimg_addr_offset + 2] <= awdata_reg[23:16];
                        img_buf[wimg_addr_offset + 3] <= awdata_reg[31:24];
                    end
                end 
                // 卷积核写入
                else if (awaddr_reg >= KER_BASE && awaddr_reg < KER_END) begin
                    case (awaddr_reg[5:0])
                        6'h00: begin kernel[0] <= awdata_reg[ 7: 0]; kernel[1] <= awdata_reg[15: 8]; 
                                     kernel[2] <= awdata_reg[23:16]; kernel[3] <= awdata_reg[31:24];end
                        6'h04: begin kernel[4] <= awdata_reg[ 7: 0]; kernel[5] <= awdata_reg[15: 8]; 
                                     kernel[6] <= awdata_reg[23:16]; kernel[7] <= awdata_reg[31:24];end
                        6'h08: begin kernel[8] <= awdata_reg[ 7: 0]; end
                        6'h20: begin coef[0] <= awdata_reg[ 7: 0]; coef[1] <= awdata_reg[15: 8]; 
                                     coef[2] <= awdata_reg[23:16]; coef[3] <= awdata_reg[31:24];end
                        6'h24: begin coef[4] <= awdata_reg[ 7: 0]; coef[5] <= awdata_reg[15: 8]; 
                                     coef[6] <= awdata_reg[23:16]; coef[7] <= awdata_reg[31:24];end
                        6'h28: begin coef[8] <= awdata_reg[ 7: 0]; coef[9] <= awdata_reg[15: 8];end
                        default: ; // 忽略其他地址
                    endcase
                end 
                // 控制寄存器写入
                else if (awaddr_reg >= CTRL_BASE && awaddr_reg < CTRL_END) begin
                    case (awaddr_reg[3:0])
                        4'h0: conv_start_reg <= awdata_reg[0];
                        4'h4: pool_start_reg <= awdata_reg[0];
                        4'h8: fc_start_reg   <= awdata_reg[0];
                        4'hc: shift_bits_reg <= awdata_reg[3:0];
                        default: ; // 忽略其他地址
                    endcase
                end
            end else begin
                axiOut_2_wready <= 0;
                conv_start_reg <= 0;
                pool_start_reg <= 0;
                fc_start_reg <= 0;
            end

            // B通道处理
            if (!axiOut_2_bvalid && axiOut_2_wready && axiOut_2_wvalid && axiOut_2_wlast) begin
                axiOut_2_bvalid <= 1;
                axiOut_2_bid <= awid_reg;
                axiOut_2_bresp <= 2'b00;
                aw_en <= 1;
            end else if (axiOut_2_bvalid && axiOut_2_bready) begin
                axiOut_2_bvalid <= 0;
            end
        end
    end

    // === AXI 读通道时序逻辑 ===
    always @(posedge aclk) begin
        if (!aresetn) begin
            axiOut_2_arready <= 0;
            axiOut_2_rvalid <= 0;
            axiOut_2_rlast <= 0;
            ar_en <= 0;
            arid_reg <= 0;
        end else begin
            // AR通道处理
            if (axiOut_2_arvalid && !ar_en) begin
                araddr_reg <= axiOut_2_araddr;
                arid_reg <= axiOut_2_arid;
                ar_en <= 1;
                axiOut_2_arready <= 1;
            end else begin
                axiOut_2_arready <= 0;
            end

            // R通道处理
            if (ar_en && !axiOut_2_rvalid) begin
                // 卷积结果读取
                if (araddr_reg >= CONV_BASE && araddr_reg < CONV_END) begin
                    if (rconv_addr_offset < 674) begin
                        axiOut_2_rdata <= {conv_buf[rconv_addr_offset + 3],conv_buf[rconv_addr_offset + 2],conv_buf[rconv_addr_offset + 1], conv_buf[rconv_addr_offset]};
                    end else begin
                        axiOut_2_rdata <= 32'b0;
                end end
                // 池化结果读取
                else if (araddr_reg >= POOL_BASE && araddr_reg < POOL_END) begin
                    if (rpool_addr_offset < 165) begin
                        axiOut_2_rdata <= {pool_buf[rpool_addr_offset + 3],pool_buf[rpool_addr_offset + 2],pool_buf[rpool_addr_offset + 1], pool_buf[rpool_addr_offset]};
                    end else if (rpool_addr_offset == 168) begin
                        axiOut_2_rdata <= {24'b0, pool_buf[rpool_addr_offset]};
                    end else begin
                        axiOut_2_rdata <= 32'b0;
                end end
                // 全链接结果读取
                else if (araddr_reg == FC_BASE && araddr_reg < FC_END) begin
                    case (araddr_reg[5:0])
                        6'h00: axiOut_2_rdata <= fc_buf[0];
                        6'h04: axiOut_2_rdata <= fc_buf[1];
                        6'h08: axiOut_2_rdata <= fc_buf[2];
                        6'h0c: axiOut_2_rdata <= fc_buf[3];
                        6'h10: axiOut_2_rdata <= fc_buf[4];
                        6'h14: axiOut_2_rdata <= fc_buf[5];
                        6'h18: axiOut_2_rdata <= fc_buf[6];
                        6'h1c: axiOut_2_rdata <= fc_buf[7];
                        6'h20: axiOut_2_rdata <= fc_buf[8];
                        6'h24: axiOut_2_rdata <= fc_buf[9];
                        default: ; // 忽略其他地址
                    endcase
                    end
                // 状态寄存器读取
                else if (araddr_reg == 32'h1f10_f210) begin
                    axiOut_2_rdata <= {31'b0, conv_done_reg};
                end else if (araddr_reg == 32'h1f10_f214) begin
                    axiOut_2_rdata <= {31'b0, pool_done_reg};
                end else begin
                    axiOut_2_rdata <= 32'b0;
                end
                axiOut_2_rvalid <= 1;
                axiOut_2_rid <= arid_reg;
                axiOut_2_rresp <= 2'b00;
                axiOut_2_rlast <= 1;
                ar_en <= 0;
            end else if (axiOut_2_rvalid && axiOut_2_rready) begin
                axiOut_2_rvalid <= 0;
                axiOut_2_rlast <= 0;
            end
        end
    end

    // === 卷积逻辑信号 ===
    reg [4:0] pe_row;                      // 行
    reg [4:0] pe_col;                      // 列
    reg pe_valid;                           // 卷积使能
    reg signed [8:0] pe_data [0:2][0:2];           // 3x3窗口数据

    wire [9:0]img_idx = (pe_row << 5) - (pe_row << 2) + pe_col;// 图像缓存地址
    
    // 卷积计算组合逻辑
    wire signed [20:0] conv_sum = 
        pe_data[0][0] * kernel[2] +
        pe_data[0][1] * kernel[1] +
        pe_data[0][2] * kernel[0] +
        pe_data[1][0] * kernel[5] +
        pe_data[1][1] * kernel[4] +
        pe_data[1][2] * kernel[3] +
        pe_data[2][0] * kernel[8] +
        pe_data[2][1] * kernel[7] +
        pe_data[2][2] * kernel[6];

    wire signed [20:0] conv_sum_shifted = conv_sum >>> shift_bits_reg;
    wire [7:0] conv_sum_result = conv_sum_shifted[20] ? 8'b0 : |conv_sum_shifted[19:8] ? 8'd255 : conv_sum_shifted[7:0];

    // === 卷积逻辑时序控制 ===
    always @(posedge aclk) begin
        if (!aresetn) begin
            pe_row <= 0;
            pe_col <= 0;
            conv_done_reg <= 0;
            pe_valid <= 0;
            // 初始化卷积窗口数据
            for (integer i = 0; i < 3; i = i + 1) begin
                for (integer j = 0; j < 3; j = j + 1) begin
                    pe_data[i][j] <= 0;
                end
            end
        end else begin
            // 启动卷积
            if (conv_start_reg && !pe_valid) begin
                pe_valid <= 1;
                pe_row <= 0;
                pe_col <= 0;
                conv_done_reg <= 0;
            end 
            // 卷积处理中
            else if (pe_valid) begin
                // 数据移位
                pe_data[0][0] <= {1'b0,img_buf[img_idx]};
                pe_data[1][0] <= {1'b0,img_buf[img_idx + 28]};
                pe_data[2][0] <= {1'b0,img_buf[img_idx + 56]};
                
                pe_data[0][1] <= pe_data[0][0];
                pe_data[1][1] <= pe_data[1][0];
                pe_data[2][1] <= pe_data[2][0];
                
                pe_data[0][2] <= pe_data[0][1];
                pe_data[1][2] <= pe_data[1][1];
                pe_data[2][2] <= pe_data[2][1];
                
                if (pe_col < 3) begin            //列小于3时：不保存结果，列自增
                    pe_col <= pe_col + 1;
                end 
                else if (pe_col == 28) begin     //列等于28时：保存结果，列回到0
                    conv_buf[img_idx - (pe_row << 1) - 3] <= conv_sum_result;
                    pe_col <= 0;
                        if (pe_row == 25) begin  //列等于28时且行等于25时计算完毕
                        pe_valid <= 0; 
                        conv_done_reg <= 1;
                        end else begin           //列等于28时：行自增
                        pe_row <= pe_row + 1;
                        end
                    end
                else begin                       //列大于2小于28时：保存结果，列自增
                    conv_buf[img_idx - (pe_row << 1) - 3] <= conv_sum_result;
                    pe_col <= pe_col + 1;
                end
            end
            else if (axiOut_2_wready && axiOut_2_wvalid) begin
                if (awaddr_reg >= CONV_BASE && awaddr_reg < CONV_END) begin
                    if (wconv_addr_offset < 673) begin
                        conv_buf[wconv_addr_offset    ] <= awdata_reg[ 7: 0];
                        conv_buf[wconv_addr_offset + 1] <= awdata_reg[15: 8];
                        conv_buf[wconv_addr_offset + 2] <= awdata_reg[23:16];
                        conv_buf[wconv_addr_offset + 3] <= awdata_reg[31:24];
                    end
                end
            end
        end
    end

    // === 池化逻辑信号 ===
    reg pool_valid;                          // 池化使能
    reg [4:0] pool_row, pool_col;           // 池化窗口位置
    reg [7:0] pool_idx;// 池化缓存地址
    wire [9:0] conv_idx = (pool_row << 5) - (pool_row << 2) - (pool_row << 1) + pool_col;// 卷积缓存地址

    // 池化最大值计算组合逻辑

    wire [7:0] max1 = (conv_buf[conv_idx] > conv_buf[conv_idx+1]) ? 
                      conv_buf[conv_idx] : conv_buf[conv_idx+1];
                      
    wire [7:0] max2 = (conv_buf[conv_idx+26] > conv_buf[conv_idx+27]) ? 
                      conv_buf[conv_idx+26] : conv_buf[conv_idx+27];
                      
    wire [7:0] pool_max = (max1 > max2) ? max1 : max2;

    // === 池化逻辑时序控制 ===
    always @(posedge aclk) begin
        if (!aresetn) begin
            pool_valid <= 0;
            pool_done_reg <= 0;
            pool_row <= 0;
            pool_col <= 0;
            pool_idx <= 0;
        end else begin
            // 启动池化
            if (pool_start_reg && !pool_valid) begin
                pool_valid <= 1;
                pool_row <= 0;
                pool_col <= 0;
                pool_idx <= 0;
                pool_done_reg <= 0;
            end 
            // 池化处理中
            else if (pool_valid) begin
                // 存储池化结果
                pool_buf[pool_idx] <= pool_max;
                
                // 更新存储位置
                pool_idx <= pool_idx + 1;
                
                // 更新池化窗口位置
                if (pool_col == 24) begin
                    pool_col <= 0;
                    if (pool_row == 24) begin
                        pool_valid <= 0;
                        pool_done_reg <= 1;
                    end else begin
                        pool_row <= pool_row + 2;
                    end
                end else begin
                    pool_col <= pool_col + 2;
                end
            end
            else if (axiOut_2_wready && axiOut_2_wvalid) begin
                if (awaddr_reg >= POOL_BASE && awaddr_reg < POOL_END) begin
                    if (wpool_addr_offset < 165) begin
                        pool_buf[wpool_addr_offset    ] <= awdata_reg[ 7: 0];
                        pool_buf[wpool_addr_offset + 1] <= awdata_reg[15: 8];
                        pool_buf[wpool_addr_offset + 2] <= awdata_reg[23:16];
                        pool_buf[wpool_addr_offset + 3] <= awdata_reg[31:24];
                    end else if (wpool_addr_offset == 168) begin
                        pool_buf[wpool_addr_offset    ] <= awdata_reg[ 7: 0];
                    end
                end
            end
        end
    end

    // === 全连接逻辑信号 ===
    reg [7:0] fc_idx;                    // 池化数据索引 (0-168)

    // 全连接计算组合逻辑
    wire signed [31:0] fc_product [0:9];
    wire signed [8:0] pool_data = {1'b0, pool_buf[fc_idx]};
    assign fc_product[0] = pool_data * coef[0];
    assign fc_product[1] = pool_data * coef[1];
    assign fc_product[2] = pool_data * coef[2];
    assign fc_product[3] = pool_data * coef[3];
    assign fc_product[4] = pool_data * coef[4];
    assign fc_product[5] = pool_data * coef[5];
    assign fc_product[6] = pool_data * coef[6];
    assign fc_product[7] = pool_data * coef[7];
    assign fc_product[8] = pool_data * coef[8];
    assign fc_product[9] = pool_data * coef[9];

    // === 全连接逻辑时序控制 ===
    always @(posedge aclk) begin
        if (!aresetn) begin
            fc_idx <= 0;
            // 初始化寄存器
            for (integer i = 0; i < 10; i = i + 1) begin
                fc_buf[i] <= 0;
            end
        end else begin
            // 启动全连接
            if (fc_start_reg) begin
                // 把当前结果加到寄存器中
                fc_buf[0] <= fc_buf[0] + fc_product[0];
                fc_buf[1] <= fc_buf[1] + fc_product[1];
                fc_buf[2] <= fc_buf[2] + fc_product[2];
                fc_buf[3] <= fc_buf[3] + fc_product[3];
                fc_buf[4] <= fc_buf[4] + fc_product[4];
                fc_buf[5] <= fc_buf[5] + fc_product[5];
                fc_buf[6] <= fc_buf[6] + fc_product[6];
                fc_buf[7] <= fc_buf[7] + fc_product[7];
                fc_buf[8] <= fc_buf[8] + fc_product[8];
                fc_buf[9] <= fc_buf[9] + fc_product[9];

                // 更新索引
                if (fc_idx == 168) begin
                    fc_idx <= 0;
                end else begin
                    fc_idx <= fc_idx + 1;
                end
            end
        end
    end


endmodule