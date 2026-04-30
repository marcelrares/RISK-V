`timescale 1ns / 1ps

module pipe_reg_mem_wb(
    input clk, reset, flush,
    input [63:0] mem_alu_result, mem_read_data, mem_pc_plus4,
    input [4:0] mem_rd,
    input mem_reg_write, mem_mem_to_reg, mem_jump,
    output reg [63:0] wb_alu_result, wb_read_data, wb_pc_plus4,
    output reg [4:0] wb_rd,
    output reg wb_reg_write, wb_mem_to_reg, wb_jump
);
    always @(posedge clk) begin
        if (reset || flush) begin
            // Curatam etapa WB la reset sau cand memoria a semnalat exceptie.
            // In special oprim reg_write, altfel s-ar putea scrie un rezultat gresit.
            wb_alu_result <= 64'b0;
            wb_read_data <= 64'b0;
            wb_pc_plus4 <= 64'b0;
            wb_rd <= 0;
            wb_reg_write <= 1'b0;
            wb_mem_to_reg <= 1'b0;
            wb_jump <= 1'b0;
        end else begin
            // Transfer normal din MEM catre WB.
            wb_alu_result <= mem_alu_result; 
            wb_read_data <= mem_read_data;
            wb_pc_plus4 <= mem_pc_plus4; 
            wb_rd <= mem_rd;
            wb_reg_write <= mem_reg_write; 
            wb_mem_to_reg <= mem_mem_to_reg; 
            wb_jump <= mem_jump;
        end
    end
endmodule
