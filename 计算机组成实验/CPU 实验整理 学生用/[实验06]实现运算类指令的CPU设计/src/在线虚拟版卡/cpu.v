// 实验06 实现运算类指令的单周期CPU（虚拟版卡：数据通路）
// cpu：单周期数据通路与操作数选择（对应教材图 7-25），例化取指、译码、寄存器堆和 ALU
// 每个时钟上升沿取指→译码→读寄存器→ALU 运算→写回同时完成，PC 更新指向下一条指令
module cpu (
    input         clock,       // 时钟，上升沿更新 PC 和寄存器堆
    input         reset,       // 高电平同步复位
    input  [4:0]  reg_index,   // 查询寄存器编号（top 取低 5 位后传入）
    output [31:0] pc,          // 当前 PC
    output [31:0] instruction, // 当前指令
    output [31:0] reg_value,   // 所查询寄存器的值
    output        reg_write    // 当前指令允许写入非零寄存器
);

    // ---- 取指 ----
    wire [31:0] pc_w;
    wire [31:0] instr_w;

    fetch_unit u_fetch_unit (
        .clock       (clock),
        .reset       (reset),
        .pc          (pc_w),
        .instruction (instr_w)
    );

    // ---- 译码 ----
    wire [4:0]  rs1_addr, rs2_addr, rd_addr;
    wire [31:0] imm;
    wire        reg_wen, op_a_pc, alu_src_imm;
    wire [3:0]  alu_op;

    decoder u_decoder (
        .instruction (instr_w),
        .rs1_addr    (rs1_addr),
        .rs2_addr    (rs2_addr),
        .rd_addr     (rd_addr),
        .imm         (imm),
        .reg_wen     (reg_wen),
        .op_a_pc     (op_a_pc),
        .alu_src_imm (alu_src_imm),
        .alu_op      (alu_op)
    );

    // ---- 读寄存器 ----
    wire [31:0] rs1_data, rs2_data;

    // ---- ALU ----
    // A 操作数：auipc 时选 PC，否则选 rs1（lui 时 decoder 已把 rs1 强制为 x0）
    // B 操作数：I/U 型选立即数，R 型选 rs2
    wire [31:0] op_a = op_a_pc ? pc_w : rs1_data;
    wire [31:0] op_b = alu_src_imm ? imm : rs2_data;
    wire [31:0] alu_result;
    wire        zf, of;

    alu u_alu (
        .a      (op_a),
        .b      (op_b),
        .alu_op (alu_op),
        .result (alu_result),
        .ZF     (zf),
        .OF     (of)
    );

    // ---- 寄存器堆（上升沿写回；qaddr 查询端口供顶层读寄存器） ----
    register_file u_register_file (
        .clock  (clock),
        .reset  (reset),
        .waddr  (rd_addr),
        .wdata  (alu_result),
        .wen    (reg_wen),
        .raddr1 (rs1_addr),
        .raddr2 (rs2_addr),
        .rdata1 (rs1_data),
        .rdata2 (rs2_data),
        .qaddr  (reg_index),
        .qdata  (reg_value)
    );

    // 输出
    assign pc          = pc_w;
    assign instruction = instr_w;
    assign reg_write   = reg_wen;

    // 调试信号（波形观察用，命名与头歌平台 Testbench 分层访问约定一致）
    wire [31:0] debug_pc       = pc_w;
    wire        debug_rf_wen   = reg_wen;
    wire [4:0]  debug_rf_wnum  = rd_addr;
    wire [31:0] debug_rf_wdata = alu_result;

endmodule
