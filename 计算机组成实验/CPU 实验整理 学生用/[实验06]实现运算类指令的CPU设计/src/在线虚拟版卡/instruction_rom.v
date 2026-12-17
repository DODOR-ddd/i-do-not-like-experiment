// 实验06 实现运算类指令的单周期CPU（虚拟版卡：指令存储器）
// instruction_rom：异步只读指令存储器，256×32 位（教材图 7-24，PC[9:2] 作字地址）
// 内置 16 条演示指令（见《端口与引脚规范》内置程序表），其余地址输出 NOP
module instruction_rom (
    input  [31:0] addr,        // 字节地址（来自 PC）
    output [31:0] instruction  // 指令码（异步读，给出地址立即出数）
);

    // NOP = addi x0, x0, 0
    localparam [31:0] NOP = 32'h00100013;

    reg [31:0] rom [0:255];

    // 内置演示程序（十六进制机器码见规范内置程序表）
    initial begin
        rom[ 0] = 32'h00700093;  // 0x00 addi  x1,  x0, 7
        rom[ 1] = 32'h00300113;  // 0x04 addi  x2,  x0, 3
        rom[ 2] = 32'h002081B3;  // 0x08 add   x3,  x1, x2
        rom[ 3] = 32'h40208233;  // 0x0C sub   x4,  x1, x2
        rom[ 4] = 32'h002112B3;  // 0x10 sll   x5,  x2, x2
        rom[ 5] = 32'h00112333;  // 0x14 slt   x6,  x2, x1
        rom[ 6] = 32'h0020B3B3;  // 0x18 sltu  x7,  x1, x2
        rom[ 7] = 32'h0020C433;  // 0x1C xor   x8,  x1, x2
        rom[ 8] = 32'h0020E4B3;  // 0x20 or    x9,  x1, x2
        rom[ 9] = 32'h0020F533;  // 0x24 and   x10, x1, x2
        rom[10] = 32'h00211593;  // 0x28 slli  x11, x2, 2
        rom[11] = 32'h00412613;  // 0x2C slti  x12, x2, 4
        rom[12] = 32'h123456B7;  // 0x30 lui   x13, 0x12345
        rom[13] = 32'h00001717;  // 0x34 auipc x14, 0x1
        rom[14] = 32'hFFF00793;  // 0x38 addi  x15, x0, -1
        rom[15] = 32'h00100013;  // 0x3C addi  x0,  x0, 1（写 x0，等于 NOP）
    end

    // 异步读：字地址 = 字节地址 [9:2]；未写入的地址初始化为 NOP
    integer i;
    initial begin
        for (i = 16; i < 256; i = i + 1)
            rom[i] = NOP;
    end

    assign instruction = rom[addr[9:2]];

endmodule
