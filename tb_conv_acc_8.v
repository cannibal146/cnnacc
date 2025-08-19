`timescale 1ns / 1ps

module tb_cnn_unit_8();
    reg aclk;
    reg aresetn;
    
    // AXI write address channel
    reg         axiOut_2_awvalid;
    wire        axiOut_2_awready;
    reg  [31:0] axiOut_2_awaddr;
    reg  [4:0]  axiOut_2_awid;
    reg  [7:0]  axiOut_2_awlen;
    reg  [2:0]  axiOut_2_awsize;
    reg  [1:0]  axiOut_2_awburst;
    reg  [0:0]  axiOut_2_awlock;
    reg  [3:0]  axiOut_2_awcache;
    reg  [2:0]  axiOut_2_awprot;
    
    // AXI write data channel
    reg         axiOut_2_wvalid;
    wire        axiOut_2_wready;
    reg  [31:0] axiOut_2_wdata;
    reg  [3:0]  axiOut_2_wstrb;
    reg         axiOut_2_wlast;
    
    // AXI write response channel
    wire        axiOut_2_bvalid;
    reg         axiOut_2_bready;
    wire [4:0]  axiOut_2_bid;
    wire [1:0]  axiOut_2_bresp;
    
    // AXI read address channel
    reg         axiOut_2_arvalid;
    wire        axiOut_2_arready;
    reg  [31:0] axiOut_2_araddr;
    reg  [4:0]  axiOut_2_arid;
    reg  [7:0]  axiOut_2_arlen;
    reg  [2:0]  axiOut_2_arsize;
    reg  [1:0]  axiOut_2_arburst;
    reg  [0:0]  axiOut_2_arlock;
    reg  [3:0]  axiOut_2_arcache;
    reg  [2:0]  axiOut_2_arprot;
    
    // AXI read data channel
    wire        axiOut_2_rvalid;
    reg         axiOut_2_rready;
    wire [31:0] axiOut_2_rdata;
    wire [4:0]  axiOut_2_rid;
    wire [1:0]  axiOut_2_rresp;
    wire        axiOut_2_rlast;
    
    // 实例化待测模块
    cnn_unit_8 uut_8 (
        .aclk(aclk),
        .aresetn(aresetn),
        .axiOut_2_awvalid(axiOut_2_awvalid),
        .axiOut_2_awready(axiOut_2_awready),
        .axiOut_2_awaddr(axiOut_2_awaddr),
        .axiOut_2_awid(axiOut_2_awid),
        .axiOut_2_awlen(axiOut_2_awlen),
        .axiOut_2_awsize(axiOut_2_awsize),
        .axiOut_2_awburst(axiOut_2_awburst),
        .axiOut_2_awlock(axiOut_2_awlock),
        .axiOut_2_awcache(axiOut_2_awcache),
        .axiOut_2_awprot(axiOut_2_awprot),
        .axiOut_2_wvalid(axiOut_2_wvalid),
        .axiOut_2_wready(axiOut_2_wready),
        .axiOut_2_wdata(axiOut_2_wdata),
        .axiOut_2_wstrb(axiOut_2_wstrb),
        .axiOut_2_wlast(axiOut_2_wlast),
        .axiOut_2_bvalid(axiOut_2_bvalid),
        .axiOut_2_bready(axiOut_2_bready),
        .axiOut_2_bid(axiOut_2_bid),
        .axiOut_2_bresp(axiOut_2_bresp),
        .axiOut_2_arvalid(axiOut_2_arvalid),
        .axiOut_2_arready(axiOut_2_arready),
        .axiOut_2_araddr(axiOut_2_araddr),
        .axiOut_2_arid(axiOut_2_arid),
        .axiOut_2_arlen(axiOut_2_arlen),
        .axiOut_2_arsize(axiOut_2_arsize),
        .axiOut_2_arburst(axiOut_2_arburst),
        .axiOut_2_arlock(axiOut_2_arlock),
        .axiOut_2_arcache(axiOut_2_arcache),
        .axiOut_2_arprot(axiOut_2_arprot),
        .axiOut_2_rvalid(axiOut_2_rvalid),
        .axiOut_2_rready(axiOut_2_rready),
        .axiOut_2_rdata(axiOut_2_rdata),
        .axiOut_2_rid(axiOut_2_rid),
        .axiOut_2_rresp(axiOut_2_rresp),
        .axiOut_2_rlast(axiOut_2_rlast)
    );
    
    // 时钟生成 (100MHz)
    always #5 aclk = ~aclk;
    
    // 测试控制变量
    integer i, j;
    reg [7:0] test_img [0:783];   // 测试图像 (28x28)
    reg [7:0] test_conv [0:675];   // 测试图像 (26x26)
    reg [7:0] test_pool [0:168];   // 测试图像 (13x13)
    reg [7:0] conv_result [0:675]; // 卷积结果 (26x26)
    reg [7:0] pool_result [0:168]; // 池化结果 (13x13)
    reg [31:0] fc_result [0:9]; // 全链接结果 (10)

    
    // 边缘检测卷积核
/*
    reg signed [15:0] test_kernel [0:8] = '{
        16'hFFFF, 16'h0000, 16'h0001, // -1, 0, 1
        16'hFFFE, 16'h0000, 16'h0002, // -2, 0, 2
        16'hFFFF, 16'h0000, 16'h0001  // -1, 0, 1
    };*/
    // reg signed [15:0] test_kernel [0:8] = '{
    //     16'h0001, 16'h0001, 16'h0001, // 1, 1, 1
    //     16'h0001, 16'h0001, 16'h0001, // 1, 1, 1
    //     16'h0001, 16'h0001, 16'h0001  // 1, 1, 1
    // };
    reg signed [7:0] test_kernel [0:8] = '{
        8'h01, 8'h00, 8'h00, // 1, 0, 0
        8'h00, 8'h00, 8'h00, // 0, 0, 0
        8'h00, 8'h00, 8'h00  // 0, 0, 0
    };
    
    // 全链接系数
    reg signed [7:0] test_coef [0:9] = '{
        8'hff, 8'hff, // -1, -1
        8'hff, 8'hff, // -1, -1
        8'hff, 8'hff, // -1, -1
        8'hff, 8'hff, // -1, -1
        8'hff, 8'hff // -1, -1
    };

    
    // AXI写任务
    task axi_write;
        input [31:0] addr;
        input [31:0] data;
        begin
            // 地址通道
            @(posedge aclk);
            axiOut_2_awaddr <= addr;
            @(posedge aclk);
            axiOut_2_awvalid <= 1'b1;
            axiOut_2_wvalid <= 1'b1;
            axiOut_2_wdata <= data;
            axiOut_2_wstrb <= 4'b1111; // 所有字节有效
            axiOut_2_wlast <= 1'b1;    // 单次传输

            axiOut_2_awid <= 5'b0;
            axiOut_2_awlen <= 8'd0;  // 突发长度1
            axiOut_2_awsize <= 3'b10; // 4字节传输
            axiOut_2_awburst <= 2'b01; // INCR
            
            // 等待地址准备好
            wait(axiOut_2_awready);
            @(posedge aclk);
            axiOut_2_awvalid <= 1'b0;
            axiOut_2_wvalid <= 1'b0;
            
            // 响应通道
            axiOut_2_bready <= 1'b1;

        end
    endtask
    
    // AXI读任务
    task axi_read;
        input [31:0] addr;
        output [31:0] data;
        begin
            // 地址通道
            @(posedge aclk);
            axiOut_2_arvalid <= 1'b1;
            axiOut_2_araddr <= addr;
            axiOut_2_arid <= 5'b0;
            axiOut_2_arlen <= 8'd0;  // 突发长度1
            axiOut_2_arsize <= 3'b10; // 4字节传输
            axiOut_2_arburst <= 2'b01; // INCR
            
            // 等待地址准备好
            wait(axiOut_2_arready);
            @(posedge aclk);
            axiOut_2_arvalid <= 1'b0;
            
            // 数据通道
            axiOut_2_rready <= 1'b1;
            wait(axiOut_2_rvalid);
            data = axiOut_2_rdata;
            @(posedge aclk);
            axiOut_2_rready <= 1'b0;
        end
    endtask
    
    // 生成测试图像 (中心矩形)
    // task generate_test_image;
    //     begin
    //         for (i = 0; i < 28; i = i + 1) begin
    //             for (j = 0; j < 28; j = j + 1) begin
    //                 // if (i >= 8 && i < 20 && j >= 8 && j < 20)
    //                 //     test_img[i*28+j] = 8'h01; // 白色矩形
    //                 // else
    //                 //     test_img[i*28+j] = 8'h01; // 黑色背景
    //                 test_img[i*28+j] = j;
    //             end
    //         end
	// 	// test_img[0] = 8'h00;
	// 	// test_img[1] = 8'h01;
	// 	// test_img[2] = 8'h02;
	// 	// test_img[28] = 8'h03;
	// 	// test_img[29] = 8'h04;
	// 	// test_img[30] = 8'h05;
	// 	// test_img[56] = 8'h06;
	// 	// test_img[57] = 8'h07;
	// 	// test_img[58] = 8'h08;
	// 	// test_img[725] = 8'h00;
	// 	// test_img[726] = 8'h01;
	// 	// test_img[727] = 8'h02;
	// 	// test_img[753] = 8'h03;
	// 	// test_img[754] = 8'h04;
	// 	// test_img[755] = 8'h05;
	// 	// test_img[781] = 8'h06;
	// 	// test_img[782] = 8'h07;
	// 	// test_img[783] = 8'h08;
    //     end
    // endtask

    // 生成测试图像 (从文件加载)
    task generate_test_image;
        integer file, i, j;
        reg [7:0] pixel;
        begin
            file = $fopen("image_data.txt", "r");
            if (file) begin
                for (i = 0; i < 28; i = i + 1) begin
                    for (j = 0; j < 28; j = j + 1) begin
                        // 读取十六进制像素值
                        if ($fscanf(file, "%h", pixel) != 1) begin
                            $display("Error reading pixel at (%0d, %0d)", i, j);
                            pixel = 8'h00;
                        end
                        test_img[i*28 + j] = pixel;
                    end
                end
                $fclose(file);
                $display("Image data loaded successfully");
            end else begin
                $display("Error: Could not open image_data.txt");
                for (i = 0; i < 784; i = i + 1) begin
                    test_img[i] = 8'h00; // 失败时初始化为0
                end
            end
        end
    endtask

    //生成测试图像
    task generate_test_conv;
        begin
            for (i = 0; i < 676; i = i + 1) begin
                    test_conv[i] = 8'hff;
            end
        end
    endtask

    //生成测试图像
    task generate_test_pool;
        begin
            for (i = 0; i < 169; i = i + 1) begin
                    test_pool[i] = 8'hff;
            end
        end
    endtask
    
    // 加载图像数据
    task load_image;
        integer i;
        begin
            $display("Loading test image...");
            for (i = 0; i < 196; i = i + 1) begin // 784/4=196次写入
                axi_write(32'h1f10_0000 + i*4, 
                         {test_img[i*4+3], test_img[i*4+2], 
                          test_img[i*4+1], test_img[i*4+0]});
            end
        end
    endtask

    // 加载卷积数据
    task load_conv;
        integer i;
        begin
            $display("Loading conv image...");
            for (i = 0; i < 169; i = i + 1) begin // 676/4=169次写入
                axi_write(32'h1f10_0400 + i*4, 
                         {test_conv[i*4+3], test_conv[i*4+2], 
                          test_conv[i*4+1], test_conv[i*4+0]});
            end
        end
    endtask

    // 加载池化数据
    task load_pool;
        integer i;
        begin
            $display("Loading pool image...");
            for (i = 0; i < 42; i = i + 1) begin // 169/4=42次写入
                axi_write(32'h1f10_0700 + i*4, 
                         {test_pool[i*4+3], test_pool[i*4+2], 
                          test_pool[i*4+1], test_pool[i*4+0]});
            end
            axi_write(32'h1f10_07a8, {24'b0, test_pool[168]});
        end
    endtask
    
    // 配置卷积核
    task load_kernel;
        begin
            $display("Configuring convolution kernel...");
            axi_write(32'h1f10_f100, {test_kernel[3], test_kernel[2], test_kernel[1], test_kernel[0]}); // 地址0
            axi_write(32'h1f10_f104, {test_kernel[7], test_kernel[6], test_kernel[5], test_kernel[4]}); // 地址4
            axi_write(32'h1f10_f108, {24'b0, test_kernel[8]}); // 地址8
        end
    endtask

    // 配置全链接系数
    task load_coef;
        begin
            $display("Configuring fullconnection coef...");
            axi_write(32'h1f10_f120, {test_coef[3], test_coef[2], test_coef[1], test_coef[0]}); // 地址0
            axi_write(32'h1f10_f124, {test_coef[7], test_coef[6], test_coef[5], test_coef[4]}); // 地址4
            axi_write(32'h1f10_f128, {16'b0, test_coef[9], test_coef[8]}); // 地址8
        end
    endtask
    
    // 启动卷积操作
    task start_conv;
        begin
            $display("Starting convolution...");
            // 设置移位位数=8 (防止溢出)
            axi_write(32'h1f10_f20c, 32'h0); 
            // 启动卷积
            axi_write(32'h1f10_f200, 32'h1);
            // axi_write(32'h1f10_f200, 32'h0);
        end
    endtask
    
    // 启动池化操作
    task start_pool;
        begin
            $display("Starting pooling...");
            axi_write(32'h1f10_f204, 32'h1);
            // axi_write(32'h1f10_f204, 32'h0);
        end
    endtask
    
    // 启动全连接操作
    task start_fc;
        begin
            $display("Starting fullconnection...");
            axi_write(32'h1f10_f208, 32'h1);
            // axi_write(32'h1f10_f208, 32'h0);
        end
    endtask

    // 读取卷积结果
    task read_conv_results;
        integer i;
        reg [31:0] rd_data;
        begin
            $display("Reading convolution results...");
            for (i = 0; i < 169; i = i + 1) begin // 676/4=169次读取
                axi_read(32'h1f10_0400 + i*4, rd_data);
                conv_result[i*4+0] = rd_data[7:0];
                conv_result[i*4+1] = rd_data[15:8];
                conv_result[i*4+2] = rd_data[23:16];
                conv_result[i*4+3] = rd_data[31:24];
            end
        end
    endtask
    
    // 读取池化结果
    task read_pool_results;
        integer i;
        reg [31:0] rd_data;
        begin
            $display("Reading pooling results...");
            for (i = 0; i < 43; i = i + 1) begin // 169/4=42.25->43次读取
                axi_read(32'h1f10_0700 + i*4, rd_data);
                pool_result[i*4+0] = rd_data[7:0];
                pool_result[i*4+1] = rd_data[15:8];
                pool_result[i*4+2] = rd_data[23:16];
                pool_result[i*4+3] = rd_data[31:24];
            end
        end
    endtask

    // 读取全链接结果
    task read_fc_results;
        integer i;
        reg [31:0] rd_data;
        begin
            $display("Reading fullconnection results...");
            for (i = 0; i < 10; i = i + 1) begin // 10次读取
                axi_read(32'h1f10_0800 + i*4, rd_data);
                fc_result[i] = rd_data;
            end
        end
    endtask
    
    // 检查卷积完成状态
    task check_conv_done;
        reg [31:0] status;
        begin
            $display("Waiting for convolution completion...");
            while(1) begin
                axi_read(32'h1f10_f210, status); // 状态寄存器地址
                if (status[0]) break;
                #100;
            end
            $display("Convolution completed at time %0t", $time);
        end
    endtask
    
    // 检查池化完成状态
    task check_pool_done;
        reg [31:0] status;
        begin
            $display("Waiting for pooling completion...");
            while(1) begin
                axi_read(32'h1f10_f214, status); // 状态寄存器地址
                if (status[0]) break;
                #100;
            end
            $display("Pooling completed at time %0t", $time);
        end
    endtask

    // 写入卷积结果（26x26 矩阵）
    task write_conv_result_to_file;
        integer file, i;
        begin
            file = $fopen("conv_results.hex", "w");
            if (file) begin
                for (i = 0; i < 676; i = i + 1) begin
                    $fwrite(file, "%h", conv_result[i]); // 写入当前数据
                    // 每写完26个数据换行（第0-25个在第0行，26-51在第1行，...）
                    if (((i + 1) % 26) == 0) 
                        $fwrite(file, "\n"); // 换行
                    else
                        $fwrite(file, " ");  // 同一行内用空格分隔
                end
                $fclose(file);
            end
        end
    endtask

    // 写入池化结果（13x13 矩阵）
    task write_pool_result_to_file;
        integer file, i;
        begin
            file = $fopen("pool_results.hex", "w");
            if (file) begin
                for (i = 0; i < 169; i = i + 1) begin
                    $fwrite(file, "%h", pool_result[i]);
                    // 每写完13个数据换行
                    if (((i + 1) % 13) == 0) 
                        $fwrite(file, "\n");
                    else
                        $fwrite(file, " ");
                end
                $fclose(file);
            end
        end
    endtask
    
    // 主测试序列
    initial begin
        // 初始化信号
        aclk = 0;
        aresetn = 0;
        axiOut_2_awvalid = 0;
        axiOut_2_awaddr = 0;
        axiOut_2_wvalid = 0;
        axiOut_2_wdata = 0;
        axiOut_2_bready = 0;
        axiOut_2_arvalid = 0;
        axiOut_2_araddr = 0;
        axiOut_2_rready = 0;
        
        // 复位
        #20 aresetn = 1;
        #30;
        
        // 生成测试图像
        generate_test_image();
        generate_test_conv();
        generate_test_pool();

        // 加载测试数据
        load_image();
        load_conv();
        load_pool();
        // 执行卷积操作
        test_kernel = '{
        8'hF2, 8'hA6, 8'h29, // 1, 0, 0
        8'h2E, 8'hA5, 8'h84, // 0, 0, 0
        8'h72, 8'h11, 8'hDB  // 0, 0, 0
        };
        load_kernel();
        start_conv();
        check_conv_done();
        read_conv_results();
        
        // 执行池化操作
        start_pool();
        check_pool_done();
        read_pool_results();

        // 执行全链接操作
        load_coef();
        start_fc();
        read_fc_results();
        for (i = 0; i < 10; i = i + 1) begin // 10次读取
            $display("FC result = %h", fc_result[i]);
        end        

        test_coef = '{
        8'h01, 8'h01, // 1, 1
        8'h01, 8'h01, // 1, 1
        8'h01, 8'h01, // 1, 1
        8'h01, 8'h01, // 1, 1
        8'h01, 8'h01 // 1, 1
        };
        load_coef();
        start_fc();
        read_fc_results();  
        for (i = 0; i < 10; i = i + 1) begin // 10次读取
            $display("FC result = %h", fc_result[i]);
        end       

        test_coef = '{
        8'h01, 8'h02, // 1, 1
        8'h03, 8'h04, // 1, 1
        8'h05, 8'h06, // 1, 1
        8'h07, 8'h08, // 1, 1
        8'h09, 8'h00 // 1, 1
        };
        load_coef();
        start_fc();
        read_fc_results();
        for (i = 0; i < 10; i = i + 1) begin // 10次读取
            $display("FC result = %h", fc_result[i]);
        end 

        for (i = 0; i < 169; i = i + 1) begin // 10次读取
            load_coef();
            start_fc();      
        end 
        read_fc_results();
        for (i = 0; i < 10; i = i + 1) begin // 10次读取
            $display("FC result = %h", fc_result[i]);
        end

        // 结果分析
        $display("Verification:");
        $display("Conv result at (13,13) = %h", conv_result[13*26+13]);
        $display("Pool result at (6,6) = %h", pool_result[6*13+6]);
        
        // 保存结果到文件
        // $writememh("conv_results.hex", conv_result);
        // $writememh("pool_results.hex", pool_result);
        write_conv_result_to_file(); // 保存卷积结果
        write_pool_result_to_file(); // 保存池化结果

        $display("Simulation completed successfully");
        $finish;
    end
    
    // 超时保护
    initial begin
        #5000000; // 5ms超时
        $display("Error: Simulation timed out!");
        $finish;
    end

    initial
    begin
        $fsdbDumpfile("e203.fsdb");
        $fsdbDumpvars("+all");
    end

endmodule
