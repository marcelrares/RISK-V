`timescale 1ns / 1ps

module pipe_reg_if_id(
    input clk, 
    input reset, 
    input flush, 
    input write_en,
    input [63:0] if_pc, 
    input [63:0] if_pc_plus4, 
    input [31:0] if_instr,
    output reg [63:0] id_pc, 
    output reg [63:0] id_pc_plus4, 
    output reg [31:0] id_instr
);

    always @(posedge clk) begin
        if (reset || flush) begin
            // La reset sau flush bagam un NOP in IF/ID.
            // Asa instructiunea gresita de dupa branch/trap nu mai ajunge sa se execute.
            id_pc <= 0; 
            id_pc_plus4 <= 0; 
            id_instr <= 32'h00000013;
        end else if (write_en) begin
            // Daca nu e stall, mutam instructiunea din fetch in decode.
            id_pc <= if_pc; 
            id_pc_plus4 <= if_pc_plus4; 
            id_instr <= if_instr;
        end
    end
endmodule
