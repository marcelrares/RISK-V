`timescale 1ns / 1ps

module pipe_reg_ex_mem(
    input clk, reset, flush,
    input [63:0] ex_alu_result, ex_rs2_data, ex_pc_plus4,
    input [2:0] ex_funct3,
    input [4:0] ex_rd,
    input ex_reg_write, ex_mem_to_reg, ex_mem_read, ex_mem_write, ex_jump,
    output reg [63:0] mem_alu_result, mem_rs2_data, mem_pc_plus4,
    output reg [2:0] mem_funct3,
    output reg [4:0] mem_rd,
    output reg mem_reg_write, mem_mem_to_reg, mem_mem_read, mem_mem_write, mem_jump
);
    always @(posedge clk) begin
        if (reset || flush) begin
            // Cand apare reset sau o exceptie de memorie, curatam registrul EX/MEM.
            // Semnalele de scriere sunt puse pe 0 ca sa nu mai aiba efecte.
            mem_alu_result <= 64'b0;
            mem_rs2_data <= 64'b0;
            mem_pc_plus4 <= 64'b0;
            mem_funct3 <= 3'b0;
            mem_rd <= 0;
            mem_reg_write <= 1'b0;
            mem_mem_to_reg <= 1'b0;
            mem_mem_read <= 1'b0;
            mem_mem_write <= 1'b0;
            mem_jump <= 1'b0;
        end else begin
            // Transfer normal din executie catre memorie.
            mem_alu_result <= ex_alu_result; 
            mem_rs2_data <= ex_rs2_data;
            mem_pc_plus4 <= ex_pc_plus4; 
            mem_funct3 <= ex_funct3;
            mem_rd <= ex_rd;
            mem_reg_write <= ex_reg_write; 
            mem_mem_to_reg <= ex_mem_to_reg;
            mem_mem_read <= ex_mem_read; 
            mem_mem_write <= ex_mem_write; 
            mem_jump <= ex_jump;
        end
    end
endmodule
