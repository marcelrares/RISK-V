`timescale 1ns / 1ps

module imm_generator(
    input  [31:0] instr,
    output reg [63:0] imm_ext
);

    // Extragere opcode, ca sa stim ce format de imediat are instructiunea.
    wire [6:0] opcode = instr[6:0];

    always @(*) begin
        // Implicit imediatul e 0. Daca instructiunea nu foloseste imediat, nu incurca.
        imm_ext = 64'b0;

        case (opcode)
            // Instructiuni de tip I: imm[11:0] este in bitii 31:20.
            7'b0000011, 7'b0010011, 7'b0011011, 7'b1100111, 7'b1110011:     imm_ext = {{52{instr[31]}}, instr[31:20]};

            // Instructiuni de tip S: imediatul e rupt in doua bucati, sus si jos.
            7'b0100011:     imm_ext = {{52{instr[31]}}, instr[31:25], instr[11:7]};

            // Instructiuni de tip B: offset-ul de branch are bitul 0 mereu 0, fiind aliniat.
            7'b1100011:     imm_ext = {{51{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};

            // Instructiuni de tip U: partea de sus se pune direct, jos sunt 12 zerouri.
            7'b0010111, 7'b0110111:     imm_ext = {{32{instr[31]}}, instr[31:12], 12'b0};

            // Instructiuni de tip J: offset-ul pentru JAL, tot cu bitul 0 pus 0.
            7'b1101111:     imm_ext = {{43{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0};

            // Daca opcode-ul nu are imediat cunoscut, ramane 0.
            default:        imm_ext = 64'b0;
        endcase
    end
endmodule
