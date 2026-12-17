// 实验06 实现运算类指令的单周期CPU（虚拟版卡：ALU）
// alu：加减、移位、比较和位运算，生成 ZF、OF（对应教材表 7-11）
module alu (
    input  [31:0] a,        // 操作数 A（寄存器 rs1 或 PC）
    input  [31:0] b,        // 操作数 B（寄存器 rs2 或立即数）
    input  [3:0]  alu_op,   // 操作选择（decoder 生成）
    output reg [31:0] result,
    output reg        ZF,   // 零标志：结果全零时为 1
    output reg        OF    // 溢出标志：有符号加、减溢出时为 1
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
