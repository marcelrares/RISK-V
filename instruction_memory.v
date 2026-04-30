`timescale 1ns / 1ps

module instruction_memory #(
    parameter MEM_SIZE = 1028,
    parameter [63:0] TRAP_VECTOR = 64'h0000000000000080
)(
    input  [63:0] pc,
    output [31:0] instr,
    output wire instr_addr_misaligned,
    output wire instr_access_fault
);

    reg [31:0] rom [0:MEM_SIZE-1];

    integer i;

    // Latimea indexului pentru ROM. La fel, evitam vectori de 0 biti daca MEM_SIZE e mic.
    localparam integer ADDR_INDEX_W = (MEM_SIZE <= 1) ? 1 : $clog2(MEM_SIZE);

    // Trap vectorul este adresa in bytes, iar ROM-ul este indexat pe instructiuni de 4 bytes.
    localparam integer TRAP_INDEX = TRAP_VECTOR[63:2];

    initial begin
        // Initial umplem memoria cu NOP-uri, ca o zona goala sa nu execute gunoi.
        for (i = 0; i < MEM_SIZE; i = i + 1)
            rom[i] = 32'h00000013; // NOP (addi x0, x0, 0)

        // Daca trap vectorul incape in ROM, punem un handler simplu: mret.
        // Nu e un OS real, doar ajuta la testarea mecanismului de exceptie.
        if (TRAP_INDEX < MEM_SIZE)
            rom[TRAP_INDEX] = 32'h30200073; // Default trap handler: mret

        // Incarcam programul din fisier hex. Trebuie ca simulatorul sa gaseasca code.hex.
        $readmemh("code.hex", rom);
    end

    // PC-ul este pe bytes, dar instructiunile au 4 bytes, deci indexul e pc[63:2].
    wire [61:0] word_addr = pc[63:2];
    wire addr_in_range = (word_addr < MEM_SIZE);
    wire [ADDR_INDEX_W-1:0] mem_index = word_addr[ADDR_INDEX_W-1:0];

    // RISC-V fara extensia compressed cere PC aliniat la 4.
    assign instr_addr_misaligned = (pc[1:0] != 2'b00);
    assign instr_access_fault = !addr_in_range;

    // Daca adresa e invalida, dam NOP pe iesire si semnalam exceptia separat.
    assign instr = (instr_addr_misaligned || instr_access_fault) ? 32'h00000013 : rom[mem_index];

endmodule
