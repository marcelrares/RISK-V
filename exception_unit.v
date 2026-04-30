`timescale 1ns / 1ps

module exception_unit #(
    parameter [63:0] TRAP_VECTOR = 64'h0000000000000080
)(
    input clk,
    input reset,
    input mret_taken,
    input if_exc_valid,
    input [63:0] if_exc_pc,
    input [63:0] if_exc_cause,
    input id_exc_valid,
    input [63:0] id_exc_pc,
    input [63:0] id_exc_cause,
    input mem_exc_valid,
    input [63:0] mem_exc_pc,
    input [63:0] mem_exc_cause,
    output wire trap_taken,
    output wire [63:0] trap_target,
    output wire [63:0] return_target,
    output reg valid,
    output reg [63:0] epc,
    output reg [63:0] cause
);
    localparam [63:0] EXC_BREAKPOINT  = 64'd3;
    localparam [63:0] EXC_ECALL_MMODE = 64'd11;

    // Prioritatea exceptiilor este MEM peste ID peste IF.
    // E o alegere normala pentru pipeline, fiindca MEM este instructiune mai veche.
    wire take_mem = mem_exc_valid;
    wire take_id = !take_mem && id_exc_valid;
    wire take_if = !take_mem && !take_id && if_exc_valid;

    // Alegem PC-ul si cauza pentru exceptia care castiga prioritatea.
    wire [63:0] selected_pc = take_mem ? mem_exc_pc : (take_id ? id_exc_pc : if_exc_pc);
    wire [63:0] selected_cause = take_mem ? mem_exc_cause : (take_id ? id_exc_cause : if_exc_cause);

    // Pentru ecall/ebreak vrem sa ne intoarcem la instructiunea urmatoare.
    // Pentru alte exceptii intoarcerea e la aceeasi instructiune, ca sa poata fi reexecutata.
    wire advance_on_return = (cause == EXC_BREAKPOINT) || (cause == EXC_ECALL_MMODE);

    assign trap_taken = take_mem || take_id || take_if;
    assign trap_target = TRAP_VECTOR;
    assign return_target = advance_on_return ? (epc + 64'd4) : epc;

    always @(posedge clk) begin
        if (reset) begin
            // La reset nu avem trap salvat.
            valid <= 1'b0;
            epc <= 64'b0;
            cause <= 64'b0;
        end else if (trap_taken) begin
            // Cand apare o exceptie, salvam PC-ul si cauza.
            // Asta tine loc de niste CSR-uri foarte simplificate.
            valid <= 1'b1;
            epc <= selected_pc;
            cause <= selected_cause;
        end else if (mret_taken) begin
            // Dupa mret consideram ca trap-ul curent s-a terminat.
            valid <= 1'b0;
        end
    end
endmodule
