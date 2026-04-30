`timescale 1ns / 1ps

module forwarding_unit(
    input [4:0] ex_rs1,
    input [4:0] ex_rs2,
    input [4:0] mem_rd,
    input mem_reg_write,
    input [4:0] wb_rd,
    input wb_reg_write,
    output reg [1:0] forward_a,
    output reg [1:0] forward_b
);
    always @(*) begin
        // Implicit nu facem forwarding, folosim valorile normale din ID/EX.
        forward_a = 2'b00;
        forward_b = 2'b00;

        // EX Hazard (prioritate 1): rezultatul e in etapa MEM si trebuie trimis inapoi in EX.
        // Asta rezolva dependente de genul add x1,... urmat imediat de add x2,x1,...
        if (mem_reg_write && (mem_rd != 0) && (mem_rd == ex_rs1))
            forward_a = 2'b10;
        if (mem_reg_write && (mem_rd != 0) && (mem_rd == ex_rs2))
            forward_b = 2'b10;

        // MEM Hazard (prioritate 2): valoarea a ajuns in WB.
        // Verificarea cu !mem... pastreaza prioritatea pentru rezultatul mai nou din MEM.
        if (wb_reg_write && (wb_rd != 0) && (wb_rd == ex_rs1) && !(mem_reg_write && (mem_rd != 0) && (mem_rd == ex_rs1)))
            forward_a = 2'b01;
        if (wb_reg_write && (wb_rd != 0) && (wb_rd == ex_rs2) && !(mem_reg_write && (mem_rd != 0) && (mem_rd == ex_rs2)))
            forward_b = 2'b01;
    end
endmodule
