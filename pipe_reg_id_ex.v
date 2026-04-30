`timescale 1ns / 1ps

module pipe_reg_id_ex(
    input clk, reset, stall, flush,
    input [63:0] id_pc, id_pc_plus4, id_rs1_data, id_rs2_data, id_imm,
    input [4:0] id_rs1, id_rs2, id_rd,
    input [2:0] id_funct3, input id_funct7_5,
    input [2:0] id_alu_op, input id_reg_write, id_mem_to_reg, id_mem_read, id_mem_write, id_alu_src, id_branch, id_jump, id_jalr, id_use_pc, id_use_zero,
    output reg [63:0] ex_pc, ex_pc_plus4, ex_rs1_data, ex_rs2_data, ex_imm,
    output reg [4:0] ex_rs1, ex_rs2, ex_rd,
    output reg [2:0] ex_funct3, 
    output reg ex_funct7_5,
    output reg [2:0] ex_alu_op, 
    output reg ex_reg_write, ex_mem_to_reg, ex_mem_read, ex_mem_write, ex_alu_src, ex_branch, ex_jump, ex_jalr, ex_use_pc, ex_use_zero
);
    always @(posedge clk) begin
        if (reset || stall || flush) begin
            // Reset, stall sau flush transforma ID/EX intr-o bula.
            // Practic stergem toate semnalele de control ca sa nu scrie nimic.
            ex_pc <= 0;
            ex_pc_plus4 <= 0;
            ex_rs1_data <= 0;
            ex_rs2_data <= 0;
            ex_imm <= 0;
            ex_rs1 <= 0;
            ex_rs2 <= 0;
            ex_rd <= 0;
            ex_funct3 <= 0;
            ex_funct7_5 <= 0;
            ex_alu_op <= 0;
            {ex_reg_write, ex_mem_to_reg, ex_mem_read, ex_mem_write, ex_alu_src, ex_branch, ex_jump, ex_jalr, ex_use_pc, ex_use_zero} <= 0;
        end else begin
            // In cazul normal, toate semnalele decodate trec spre etapa EX.
            ex_pc <= id_pc; 
            ex_pc_plus4 <= id_pc_plus4; 
            ex_rs1_data <= id_rs1_data; 
            ex_rs2_data <= id_rs2_data; 
            ex_imm <= id_imm; 
            ex_rs1 <= id_rs1; 
            ex_rs2 <= id_rs2; 
            ex_rd <= id_rd; 
            ex_funct3 <= id_funct3; 
            ex_funct7_5 <= id_funct7_5;
            ex_alu_op <= id_alu_op; 
            ex_reg_write <= id_reg_write; 
            ex_mem_to_reg <= id_mem_to_reg;
            ex_mem_read <= id_mem_read; 
            ex_mem_write <= id_mem_write; 
            ex_alu_src <= id_alu_src;
            ex_branch <= id_branch; 
            ex_jump <= id_jump; 
            ex_jalr <= id_jalr;
            ex_use_pc <= id_use_pc;
            ex_use_zero <= id_use_zero;
        end
    end
endmodule
