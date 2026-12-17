// 实验06 实现运算类指令的单周期CPU（虚拟版卡平台顶层）
// top 连接 CPU 并提供寄存器查询和写回指示
// reg_index 取低 5 位作为查询寄存器编号
module top (
    input         clock,          // CLK 绑定 clock，驱动 PC 和寄存器堆更新
    input         reset,          // SW00 高电平同步复位
    input  [31:0] reg_index,      // INPUT0 查询寄存器编号，取低 5 位
    output [31:0] pc,             // OUTPUT0 当前 PC
    output [31:0] instruction,    // OUTPUT1 当前指令
    output [31:0] register_value, // OUTPUT2 所查询寄存器的值
    output        reg_write       // L00 当前指令允许写入非零寄存器
);

    // 例化单周期 CPU
    cpu u_cpu (
        .clock          (clock),
        .reset          (reset),
        .reg_index      (reg_index[4:0]),
        .pc             (pc),
        .instruction    (instruction),
        .reg_value      (register_value),
        .reg_write      (reg_write)
    );

endmodule
