// 实验06 实现运算类指令的单周期CPU（虚拟版卡：译码器）
// decoder：指令译码、立即数扩展、寄存器地址和 ALU 控制（对应教材表 7-9、表 7-11）
// 支持指令集：R 型 add/sub/sll/slt/sltu/xor/or/and，
//             I 型 addi/slli/slti/sltiu/xori/ori/andi/srli/srai，
//             U 型 lui/auipc；其余指令不写回（含 NOP）
module decoder (
    input  [31:0] instruction,   // 当前指令
    output [4:0]  rs1_addr,      // 源寄存器 1 地址
    output [4:0]  rs2_addr,      // 源寄存器 2 地址
    output [4:0]  rd_addr,       // 目的寄存器地址
    output [31:0] imm,           // 立即数（已符号/零扩展到 32 位）
    output        reg_wen,       // 允许写回非零寄存器（rd 有效且 rd≠0）
    output        op_a_pc,       // ALU A 操作数选择：1=PC（auipc）
    output        alu_src_imm,   // ALU B 操作数选择：1=立即数
    output [3:0]  alu_op         // ALU 操作码（编码同 ALU，见下）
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

    // 允许写入非零寄存器：有效写回类 且 rd≠0（x0 恒为零，写 x0 等效 NOP）
    assign reg_wen   = base_wen && (rd_addr != 5'd0);
    assign op_a_pc   = op_a_pc_r;
    assign alu_src_imm = alu_src_imm_r;
    assign alu_op    = alu_op_r;
    assign imm       = imm_r;
    assign rs1_addr  = rs1_r;

endmodule
