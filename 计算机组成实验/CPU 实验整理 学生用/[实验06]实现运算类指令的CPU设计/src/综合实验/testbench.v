`timescale 1ns / 1ps

// 综合实验自检激励：教材第 7 章测试程序跑通单周期 CPU
// 编译方式（instruction_rom 用综合实验版替换，其余取在线虚拟版卡目录）：
//   iverilog -g2001 -o sim.vvp 综合实验/testbench.v 综合实验/instruction_rom.v \
//            在线虚拟版卡/{cpu,fetch_unit,decoder,register_file,alu}.v
// 流程：同步复位（复位期间 2 个上升沿，xN=N）→ 顺序执行 20 条指令（20 个上升沿）
//   → PC=0x50 → 逐一核对教材注释给出的 x1~x17 预期值。
// 自动比对，全部通过打印 ALL TESTS PASSED。
module tb_cpu_test;

    reg         clock;
    reg         reset;
    reg  [4:0]  reg_index;
    wire [31:0] pc;
    wire [31:0] instruction;
    wire [31:0] register_value;
    wire        reg_write;

    integer errors;

    // 直接例化 CPU（虚拟版卡版本，寄存器查询走显式端口）
    cpu u_cpu (
        .clock          (clock),
        .reset          (reset),
        .reg_index      (reg_index),
        .pc             (pc),
        .instruction    (instruction),
        .reg_value      (register_value),
        .reg_write      (reg_write)
    );

    initial clock = 1'b0;
    always #10 clock = ~clock;

    initial begin
        $dumpfile("tb_cpu_test.vcd");
        $dumpvars(0, tb_cpu_test);
    end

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
                $display("[%0t] PASS %0s : x%0d=%h", $time, name, ridx, register_value);
            end
        end
    endtask

    initial begin
        errors    = 0;
        clock     = 1'b0;
        reset     = 1'b1;
        reg_index = 5'd0;

        // 同步复位：复位期间经历 2 个上升沿
        #25;
        @(posedge clock);
        @(posedge clock);
        #1;
        check_reg(5'd1, 32'h00000001, "reset init x1=1 (xN=N)");

        // 释放复位，顺序执行 20 条指令
        @(negedge clock);
        reset = 1'b0;
        repeat (20) @(posedge clock);
        #1;

        // 20 条指令执行完，PC 应为 0x50（auipc 之后取下一条 NOP）
        if (pc !== 32'h00000050) begin
            errors = errors + 1;
            $display("[%0t] FAIL final PC=%h(exp=00000050)", $time, pc);
        end
        else begin
            $display("[%0t] PASS final PC=%h", $time, pc);
        end

        // 教材注释给出的预期寄存器值
        check_reg(5'd1,  32'h12345678, "x1 lui+addi");
        check_reg(5'd2,  32'h87654321, "x2 lui+addi");
        check_reg(5'd3,  32'h99999999, "x3 add");
        check_reg(5'd4,  32'h12345678, "x4 sub");
        check_reg(5'd5,  32'h11111111, "x5 lui+addi");
        check_reg(5'd6,  32'h10101010, "x6 and");
        check_reg(5'd7,  32'h13355779, "x7 or");
        check_reg(5'd8,  32'h03254769, "x8 xor");
        check_reg(5'd9,  32'h00000001, "x9 sltu");
        check_reg(5'd10, 32'h11110000, "x10 sll (x6[4:0]=16)");
        check_reg(5'd11, 32'hFFFFFFFF, "x11 addi -1");
        check_reg(5'd12, 32'h000000FF, "x12 andi");
        check_reg(5'd13, 32'hFFFFFF00, "x13 xori");
        check_reg(5'd14, 32'hFFFFFFF8, "x14 slli");
        check_reg(5'd15, 32'h00000005, "x15 addi");
        check_reg(5'd16, 32'h00000001, "x16 slti");
        check_reg(5'd17, 32'h0000004C, "x17 auipc");

        // 结束
        if (errors == 0)
            $display("=== ALL TESTS PASSED ===");
        else
            $display("=== %0d CHECK(S) FAILED ===", errors);
        $finish;
    end

    initial begin
        #100000;
        $display("=== TIMEOUT ===");
        $finish;
    end

endmodule
