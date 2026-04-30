`timescale 1ns / 1ps

module register_file(
    input clk,
    input reg_write,
    input [4:0] rs1,
    input [4:0] rs2,
    input [4:0] rd,
    input [63:0] write_data,
    output [63:0] read_data1,
    output [63:0] read_data2
);

    // Banca de 32 registre pe 64 biti, adica stil RV64.
    reg [63:0] rf [31:0];
    integer i;

    initial begin
        // Initializam registrele la 0 pentru simulare. In hardware real poate fi altfel,
        // dar pentru laborator e mult mai usor de verificat asa.
        for (i=0; i<32; i=i+1)
            rf[i] = 64'b0;
    end

    // Citirile sunt asincrone. Registrul x0 este fortat la 0, cum cere RISC-V.
    assign read_data1 = (rs1 == 0) ? 0 : rf[rs1];
    assign read_data2 = (rs2 == 0) ? 0 : rf[rs2];

    always @(negedge clk) begin
        // Scriem pe front negativ ca sa simplificam interactiunea cu pipeline-ul.
        // E putin mai "de laborator", dar ajuta sa se vada datele scrise in acelasi ciclu.
        if (reg_write && rd != 0)
            rf[rd] <= write_data;
    end

`ifndef SYNTHESIS
    always @(posedge clk) begin
        // Verificare pentru simulare: x0 nu are voie sa fie corupt.
        if (rf[0] !== 64'b0)
            $fatal(1, "x0 register corrupted: expected 0, got 0x%016h", rf[0]);
    end
`endif
endmodule
