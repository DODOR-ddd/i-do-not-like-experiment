`timescale 1ns / 1ps

// 实验06 实现运算类指令的单周期CPU（仅用于 Vivado 本地仿真，不上传到虚拟版卡平台）
// 仿真顶层：tb_top。流程与《端口与引脚规范》一致：
//   同步复位（复位期间经历 2 个上升沿，PC 保持 0，寄存器堆 xN=N）
//   → 解除复位顺序执行内置 16 条指令 → 16 个上升沿后 PC=00000040
//   → 通过 INPUT0 查询通道核对 x0~x15 全部预期值（规范"完成后的寄存器值"表）
// 自动比对，全部通过打印 ALL TESTS PASSED。
module tb_top;

    reg         clock;
    reg         reset;
    reg  [31:0] reg_index;
    wire [31:0] pc;
    wire [31:0] instruction;
    wire [31:0] register_value;
    wire        reg_write;

    integer errors;

    // 例化被测顶层
    top u_top (
        .clock          (clock),
        .reset          (reset),
        .reg_index      (reg_index),
        .pc             (pc),
        .instruction    (instruction),
        .register_value (register_value),
        .reg_write      (reg_write)
    );

    // 时钟：周期 20ns（对应网页"传信号"每次切换 CLK）
    initial clock = 1'b0;
    always #10 clock = ~clock;

    // 波形（Vivado 中可在 Wave 窗口查看，此处另存 vcd 便于离线分析）
    initial begin
        $dumpfile("tb_top.vcd");
        $dumpvars(0, tb_top);
    end

    // 查询寄存器并比对：切换 reg_index（组合读）后 1ns 采样
    task check_reg(
        input [4:0]   ridx,
        input [31:0]  exp_val,
        input [255:0] name
    );
        begin
            reg_index = {27'b0, ridx};
            #1;
            if (register_value !== exp_val) begin
                errors = errors + 1;
                $display("[%0t] FAIL %0s : x%0d=%h(exp=%h)",
                         $time, name, ridx, register_value, exp_val);
            end
            else begin
                $display("[%0t] PASS %0s : x%0d=%h",
                         $time, name, ridx, register_value);
            end
        end
    endtask

    // 状态比对：PC / 指令 / 写回指示
    task check_state(
        input [31:0]  exp_pc,
        input [31:0]  exp_instr,
        input         exp_we,
        input [255:0] name
    );
        begin
            #1;
            if (pc !== exp_pc || instruction !== exp_instr || reg_write !== exp_we) begin
                errors = errors + 1;
                $display("[%0t] FAIL %0s", $time, name);
                $display("       pc=%h(exp=%h) instr=%h(exp=%h) reg_write=%b(exp=%b)",
                         pc, exp_pc, instruction, exp_instr, reg_write, exp_we);
            end
            else begin
                $display("[%0t] PASS %0s : pc=%h instr=%h we=%b",
                         $time, name, pc, instruction, reg_write);
            end
        end
    endtask

    initial begin
        errors    = 0;
        clock     = 1'b0;
        reset     = 1'b1;
        reg_index = 32'h00000001;

        // 1) 同步复位：复位期间经历 2 个上升沿，PC 保持 0，寄存器堆 xN=N
        #25;                                  // t=25
        @(posedge clock);                     // t=30
        @(posedge clock);                     // t=50
        #1;                                   // t=51
        check_state(32'h00000000, 32'h00700093, 1'b1, "during reset: PC=0, inst=rom[0]");
        check_reg(5'd0,  32'h00000000, "reset init x0=0");
        check_reg(5'd1,  32'h00000001, "reset init x1=1 (xN=N)");
        check_reg(5'd7,  32'h00000007, "reset init x7=7 (xN=N)");
        check_reg(5'd31, 32'h0000001F, "reset init x31=31 (xN=N)");

        // 2) 释放复位，顺序执行 16 条指令（每拍核对一条的写回结果）
        @(negedge clock);                     // t=60
        reset = 1'b0;
        @(posedge clock); #1;                 // t=71，inst1 addi x1,x0,7
        check_reg(5'd1, 32'h00000007, "inst1 addi x1=7");
        @(posedge clock); #1;                 // t=91，inst2 addi x2,x0,3
        check_reg(5'd2, 32'h00000003, "inst2 addi x2=3");
        @(posedge clock); #1;                 // t=111，inst3 add x3,x1,x2
        check_reg(5'd3, 32'h0000000A, "inst3 add x3=A");
        @(posedge clock); #1;                 // t=131，inst4 sub x4,x1,x2
        check_reg(5'd4, 32'h00000004, "inst4 sub x4=4");

        // 3) 剩余 12 条一次执行完
        repeat (12) @(posedge clock);
        #1;                                   // t=371：PC 应到达 0x40

        // 4) 结束状态核对（规范"完成后的寄存器值"表）
        check_state(32'h00000040, 32'h00100013, 1'b0, "end: PC=0x40, inst=NOP, we=0");
        check_reg(5'd0,  32'h00000000, "final x0");
        check_reg(5'd1,  32'h00000007, "final x1");
        check_reg(5'd2,  32'h00000003, "final x2");
        check_reg(5'd3,  32'h0000000A, "final x3");
        check_reg(5'd4,  32'h00000004, "final x4");
        check_reg(5'd5,  32'h00000018, "final x5 (sll)");
        check_reg(5'd6,  32'h00000001, "final x6 (slt)");
        check_reg(5'd7,  32'h00000000, "final x7 (sltu)");
        check_reg(5'd8,  32'h00000004, "final x8 (xor)");
        check_reg(5'd9,  32'h00000007, "final x9 (or)");
        check_reg(5'd10, 32'h00000003, "final x10 (and)");
        check_reg(5'd11, 32'h0000000C, "final x11 (slli)");
        check_reg(5'd12, 32'h00000001, "final x12 (slti)");
        check_reg(5'd13, 32'h12345000, "final x13 (lui)");
        check_reg(5'd14, 32'h00001034, "final x14 (auipc)");
        check_reg(5'd15, 32'hFFFFFFFF, "final x15 (addi -1)");
        check_reg(5'd16, 32'h00000010, "final x16 untouched=16");
        check_reg(5'd31, 32'h0000001F, "final x31 untouched=31");

        // 结束
        if (errors == 0)
            $display("=== ALL TESTS PASSED ===");
        else
            $display("=== %0d CHECK(S) FAILED ===", errors);
        $finish;
    end

    // 仿真超时保护
    initial begin
        #100000;
        $display("=== TIMEOUT: simulation did not finish ===");
        $finish;
    end

endmodule
