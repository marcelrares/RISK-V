`timescale 1ns / 1ps

module hazard_detection(
    input [4:0] id_rs1,
    input [4:0] id_rs2,
    input [4:0] ex_rd,
    input ex_mem_read,
    output reg pc_write,
    output reg if_id_write,
    output reg stall
);
    always @(*) begin
        // Detectam cazul clasic load-use:
        // instructiunea din EX face load, iar instructiunea din ID vrea acelasi registru.
        // Datele din memorie nu sunt gata destul de repede, deci trebuie o bula.
        if (ex_mem_read && (ex_rd != 0) && ((ex_rd == id_rs1) || (ex_rd == id_rs2))) begin
            pc_write = 0;     // Ingheata PC-ul, ca sa nu luam alta instructiune.
            if_id_write = 0;  // Ingheata registrul IF/ID, deci instructiunea ramane in decode.
            stall = 1;        // Baga o bula in ID/EX, practic un NOP.
        end else begin
            // Daca nu avem hazard, pipeline-ul curge normal.
            pc_write = 1;
            if_id_write = 1;
            stall = 0;
        end
    end
endmodule
