// 综合实验：教材第 7 章测试程序版指令 ROM
// 与实验06 instruction_rom 同接口（256×32，PC[9:2] 字地址，异步读，其余地址输出 NOP），
// 内置教材"测试程序"全部 20 条指令，用于综合验证运算类指令单周期 CPU。
// 编译时用本文件替换在线虚拟版卡的 instruction_rom.v 即可。
module instruction_rom (
    input  [31:0] addr,        // 字节地址（来自 PC）
    output [31:0] instruction  // 指令码（异步读）
);

    // NOP = addi x0, x0, 0
    localparam [31:0] NOP = 32'h00100013;

    reg [31:0] rom [0:255];

    // 教材测试程序（机器码经逐字段编码核验）
    initial begin
        rom[ 0] = 32'h123450B7;  // 0x00 lui   x1,  0x12345
        rom[ 1] = 32'h67808093;  // 0x04 addi  x1,  x1, 0x678   ; x1=12345678
        rom[ 2] = 32'h87654137;  // 0x08 lui   x2,  0x87654
        rom[ 3] = 32'h32110113;  // 0x0C addi  x2,  x2, 0x321   ; x2=87654321
        rom[ 4] = 32'h002081B3;  // 0x10 add   x3,  x1, x2      ; x3=99999999
        rom[ 5] = 32'h40218233;  // 0x14 sub   x4,  x3, x2      ; x4=12345678
        rom[ 6] = 32'h111112B7;  // 0x18 lui   x5,  0x11111
        rom[ 7] = 32'h11128293;  // 0x1C addi  x5,  x5, 0x111   ; x5=11111111
        rom[ 8] = 32'h0042F333;  // 0x20 and   x6,  x5, x4      ; x6=10101010
        rom[ 9] = 32'h0042E3B3;  // 0x24 or    x7,  x5, x4      ; x7=13355779
        rom[10] = 32'h0042C433;  // 0x28 xor   x8,  x5, x4      ; x8=03254769
        rom[11] = 32'h0042B4B3;  // 0x2C sltu  x9,  x5, x4      ; x9=00000001
        rom[12] = 32'h00629533;  // 0x30 sll   x10, x5, x6      ; x10=11110000
        rom[13] = 32'hFFF00593;  // 0x34 addi  x11, x0, -1      ; x11=ffffffff
        rom[14] = 32'h0FF5F613;  // 0x38 andi  x12, x11, 0xff   ; x12=000000ff
        rom[15] = 32'h0FF5C693;  // 0x3C xori  x13, x11, 0xff   ; x13=ffffff00
        rom[16] = 32'h00359713;  // 0x40 slli  x14, x11, 3      ; x14=fffffff8
        rom[17] = 32'h00500793;  // 0x44 addi  x15, x0, 5       ; x15=00000005
        rom[18] = 32'h0FF7A813;  // 0x48 slti  x16, x15, 0xff   ; x16=00000001
        rom[19] = 32'h00000897;  // 0x4C auipc x17, 0x0        ; x17=0000004c
    end

    // 其余地址输出 NOP
    integer i;
    initial begin
        for (i = 20; i < 256; i = i + 1)
            rom[i] = NOP;
    end

    assign instruction = rom[addr[9:2]];

endmodule
