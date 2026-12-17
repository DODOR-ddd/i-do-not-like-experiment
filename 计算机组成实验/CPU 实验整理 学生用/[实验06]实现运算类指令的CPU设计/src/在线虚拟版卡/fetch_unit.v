// 实验06 实现运算类指令的单周期CPU（虚拟版卡：取指部件）
// fetch_unit：PC 同步复位，每个非复位上升沿加 4；例化指令 ROM 完成取指
// top → cpu → fetch_unit → instruction_rom
module fetch_unit (
    input         clock,       // 时钟，上升沿更新 PC
    input         reset,       // 高电平同步复位
    output [31:0] pc,          // 当前 PC，字节地址
    output [31:0] instruction  // 当前指令（来自指令 ROM，异步读）
);

    reg [31:0] PC;

    // 同步复位：复位期间上升沿 PC 保持 0；正常工作时每个上升沿 PC+4
    always @(posedge clock) begin
        if (reset)
            PC <= 32'b0;
        else
            PC <= PC + 32'd4;
    end

    // 例化指令存储器（异步读，PC 作字节地址）
    instruction_rom u_instruction_rom (
        .addr        (PC),
        .instruction (instruction)
    );

    assign pc = PC;

endmodule
