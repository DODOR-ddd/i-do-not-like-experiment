// 实验06 实现运算类指令的单周期CPU（虚拟版卡：寄存器堆）
// register_file：32×32 位，双端口组合读、时钟上升沿写
// 初始化和复位时 xN=N（x1=1、x2=2…），x0 只读恒为零
// 复位为同步复位（与《端口与引脚规范》一致）
module register_file (
    input         clock,
    input         reset,       // 高电平同步复位：复位时 xN=N
    input  [4:0]  waddr,       // 写地址（rd）
    input  [31:0] wdata,       // 写数据（ALU 结果）
    input         wen,         // 写使能（decoder reg_wen，已排除 rd=0）
    input  [4:0]  raddr1,      // 读地址 1（rs1）
    input  [4:0]  raddr2,      // 读地址 2（rs2）
    output [31:0] rdata1,      // 读数据 1
    output [31:0] rdata2,      // 读数据 2
    input  [4:0]  qaddr,       // 查询地址（顶层寄存器查询）
    output [31:0] qdata        // 查询数据
);

    reg [31:0] x [0:31];

    integer i;

    // 上电初始化 xN=N（x0=0）
    initial begin
        for (i = 0; i < 32; i = i + 1)
            x[i] = i;
    end

    // 同步复位 xN=N；否则上升沿且写使能时写回（x0 双重保护，永不被写）
    always @(posedge clock) begin
        if (reset) begin
            for (i = 0; i < 32; i = i + 1)
                x[i] <= i;
        end
        else if (wen && waddr != 5'd0) begin
            x[waddr] <= wdata;
        end
    end

    // 双端口组合读（x0 从未被写且初始化为 0，读 x0 恒得 0）
    assign rdata1 = x[raddr1];
    assign rdata2 = x[raddr2];
    assign qdata  = x[qaddr];

endmodule
