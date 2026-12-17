// 实验06 实现运算类指令的单周期CPU（头歌在线编程）
// cpu.v 为单文件、多模块实现，包含 cpu、fetch_unit、decoder、register_file、alu 五个模块
// cpu 连接讲义图 7-25 的数据通路，fetch_unit 更新 PC，decoder 生成表 7-9 的控制信号，
// register_file 实现双读单写，alu 执行运算
// 指令存储器通过 imem_addr、imem_data 连接头歌平台，本文件不内置 ROM
// 复位为高电平同步复位，寄存器堆初始化和复位时 xN=N，x0 始终为 0
// 保留供平台 Testbench 分层访问的 debug_pc、debug_rf_wen、debug_rf_wnum、debug_rf_wdata

// ============================================================
// cpu：单周期数据通路与操作数选择
// ============================================================
module cpu (
    input         clock,       // 时钟，上升沿更新 PC 和寄存器堆
    input         reset,       // 高电平同步复位
    output [31:0] imem_addr,   // 当前 PC，字节地址
    input  [31:0] imem_data,   // 平台提供的当前指令
    output [31:0] dmem_addr,   // 数据存储器地址，本实验固定为 0
    output        dmem_wen,    // 数据存储器写使能，本实验固定为 0
    output [31:0] dmem_wdata,  // 写入数据，本实验固定为 0
    input  [31:0] dmem_rdata   // 数据存储器读出数据，本实验不使用
);

    // ---- 取指 ----
    wire [31:0] pc_w;
    wire [31:0] instr_w;

    fetch_unit u_fetch_unit (
        .clock       (clock),
        .reset       (reset),
        .imem_data   (imem_data),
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

    // ---- 寄存器堆（上升沿写回；查询地址头歌不用，接 0） ----
    wire [31:0] reg_value_unused;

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
        .qaddr  (5'b0),
        .qdata  (reg_value_unused)
    );

    // 数据存储器接口：本实验固定为 0，不使用
    assign dmem_addr  = 32'b0;
    assign dmem_wen   = 1'b0;
    assign dmem_wdata = 32'b0;

    // 输出当前 PC
    assign imem_addr = pc_w;

    // 平台 Testbench 分层访问的调试信号
    wire [31:0] debug_pc       = pc_w;
    wire        debug_rf_wen   = reg_wen;
    wire [4:0]  debug_rf_wnum  = rd_addr;
    wire [31:0] debug_rf_wdata = alu_result;

endmodule

// ============================================================
// fetch_unit：取指部件，PC 同步复位，每个非复位上升沿加 4
// ============================================================
module fetch_unit (
    input         clock,
    input         reset,
    input  [31:0] imem_data,    // 平台提供的当前指令（异步读，PC 作地址）
    output [31:0] pc,
    output [31:0] instruction
);

    reg [31:0] PC;

    // 同步复位：复位期间上升沿 PC 保持 0；正常工作时每个上升沿 PC+4
    always @(posedge clock) begin
        if (reset)
            PC <= 32'b0;
        else
            PC <= PC + 32'd4;
    end

    assign pc          = PC;
    assign instruction = imem_data;

endmodule

// ============================================================
// decoder：译码、立即数扩展、寄存器地址和 ALU 控制（表 7-9、表 7-11）
// 支持指令集：R 型 add/sub/sll/slt/sltu/xor/or/and，
//             I 型 addi/slli/slti/sltiu/xori/ori/andi/srli/srai，
//             U 型 lui/auipc；其余指令不写回（含 NOP）
// ============================================================
module decoder (
    input  [31:0] instruction,
    output [4:0]  rs1_addr,
    output [4:0]  rs2_addr,
    output [4:0]  rd_addr,
    output [31:0] imm,
    output        reg_wen,      // 允许写回非零寄存器（rd 有效且 rd≠0）
    output        op_a_pc,      // ALU A 操作数选择：1=PC（auipc）
    output        alu_src_imm,  // ALU B 操作数选择：1=立即数
    output [3:0]  alu_op        // ALU 操作码
);

    // ALU 操作码：0000 add / 0001 sll / 0010 slt / 0011 sltu / 0100 xor
    //            0101 srl / 0110 or / 0111 and / 1000 sub / 1101 sra
    wire [6:0] opcode = instruction[6:0];
    wire [2:0] funct3 = instruction[14:12];
    wire [6:0] funct7 = instruction[31:25];

    assign rs2_addr = instruction[24:20];
    assign rd_addr  = instruction[11:7];

    reg        base_wen;
    reg        op_a_pc_r;
    reg        alu_src_imm_r;
    reg [3:0]  alu_op_r;
    reg [31:0] imm_r;
    reg [4:0]  rs1_r;

    always @(*) begin
        base_wen      = 1'b0;
        op_a_pc_r     = 1'b0;
        alu_src_imm_r = 1'b0;
        alu_op_r      = 4'b0000;
        imm_r         = 32'b0;
        rs1_r         = instruction[19:15];

        case (opcode)
            // R 型运算指令
            7'b0110011: begin
                base_wen = 1'b1;
                case (funct3)
                    3'b000:  alu_op_r = funct7[5] ? 4'b1000 : 4'b0000; // sub / add
                    3'b001:  alu_op_r = 4'b0001;                       // sll
                    3'b010:  alu_op_r = 4'b0010;                       // slt
                    3'b011:  alu_op_r = 4'b0011;                       // sltu
                    3'b100:  alu_op_r = 4'b0100;                       // xor
                    3'b101:  alu_op_r = funct7[5] ? 4'b1101 : 4'b0101; // sra / srl
                    3'b110:  alu_op_r = 4'b0110;                       // or
                    3'b111:  alu_op_r = 4'b0111;                       // and
                    default: alu_op_r = 4'b0000;
                endcase
            end
            // I 型运算指令：imm = 符号扩展 inst[31:20]
            7'b0010011: begin
                base_wen      = 1'b1;
                alu_src_imm_r = 1'b1;
                imm_r         = {{20{instruction[31]}}, instruction[31:20]};
                case (funct3)
                    3'b000:  alu_op_r = 4'b0000;                       // addi
                    3'b001:  alu_op_r = 4'b0001;                       // slli
                    3'b010:  alu_op_r = 4'b0010;                       // slti
                    3'b011:  alu_op_r = 4'b0011;                       // sltiu
                    3'b100:  alu_op_r = 4'b0100;                       // xori
                    3'b101:  alu_op_r = funct7[5] ? 4'b1101 : 4'b0101; // srai / srli
                    3'b110:  alu_op_r = 4'b0110;                       // ori
                    3'b111:  alu_op_r = 4'b0111;                       // andi
                    default: alu_op_r = 4'b0000;
                endcase
            end
            // lui：A 操作数强制取 x0（读出恒 0），结果 = imm
            7'b0110111: begin
                base_wen      = 1'b1;
                alu_src_imm_r = 1'b1;
                rs1_r         = 5'b0;
                imm_r         = {instruction[31:12], 12'b0};
                alu_op_r      = 4'b0000;                            // add 0+imm
            end
            // auipc：A 操作数选 PC，结果 = PC + imm
            7'b0010111: begin
                base_wen      = 1'b1;
                alu_src_imm_r = 1'b1;
                op_a_pc_r     = 1'b1;
                imm_r         = {instruction[31:12], 12'b0};
                alu_op_r      = 4'b0000;                            // add PC+imm
            end
            default: begin
                base_wen = 1'b0;                                   // 其余指令不写回
            end
        endcase
    end

    // 允许写入非零寄存器：有效写回类 且 rd≠0
    assign reg_wen     = base_wen && (rd_addr != 5'd0);
    assign op_a_pc     = op_a_pc_r;
    assign alu_src_imm = alu_src_imm_r;
    assign alu_op      = alu_op_r;
    assign imm         = imm_r;
    assign rs1_addr    = rs1_r;

endmodule

// ============================================================
// register_file：32×32 位，双端口组合读、上升沿写
// 初始化和复位时 xN=N，x0 只读恒为零；同步复位
// ============================================================
module register_file (
    input         clock,
    input         reset,
    input  [4:0]  waddr,
    input  [31:0] wdata,
    input         wen,
    input  [4:0]  raddr1,
    input  [4:0]  raddr2,
    output [31:0] rdata1,
    output [31:0] rdata2,
    input  [4:0]  qaddr,
    output [31:0] qdata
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

    assign rdata1 = x[raddr1];
    assign rdata2 = x[raddr2];
    assign qdata  = x[qaddr];

endmodule

// ============================================================
// alu：加减、移位、比较和位运算，生成 ZF、OF（表 7-11）
// ============================================================
module alu (
    input  [31:0] a,
    input  [31:0] b,
    input  [3:0]  alu_op,
    output reg [31:0] result,
    output reg        ZF,
    output reg        OF
);

    wire signed [31:0] sa = a;
    wire signed [31:0] sb = b;

    always @(*) begin
        OF = 1'b0;                       // 只有加、减可能溢出
        case (alu_op)
            4'b0000: begin               // add
                result = a + b;
                OF = (a[31] == b[31]) && (result[31] != a[31]);
            end
            4'b0001: result = a << b[4:0];                // sll
            4'b0010: result = (sa < sb) ? 32'd1 : 32'd0;  // slt  有符号比较
            4'b0011: result = (a  < b ) ? 32'd1 : 32'd0;  // sltu 无符号比较
            4'b0100: result = a ^ b;                      // xor
            4'b0101: result = a >> b[4:0];                // srl
            4'b0110: result = a | b;                      // or
            4'b0111: result = a & b;                      // and
            4'b1000: begin               // sub
                result = a - b;
                OF = (a[31] != b[31]) && (result[31] != a[31]);
            end
            4'b1101: result = sa >>> b[4:0];              // sra 算术右移
            default: result = 32'b0;
        endcase
        ZF = (result == 32'b0);
    end

endmodule
