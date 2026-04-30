`timescale 1ns / 1ps

module alu_control(
    input [2:0] alu_op,
    input [2:0] funct3,
    input funct7_5,
    output reg [3:0] alu_ctrl
);
    always @(*) begin
        // Valoare initiala, ca sa nu ramana alu_ctrl din alta instructiune.
        alu_ctrl = 4'b0000;

        // alu_op vine din control_unit si spune familia instructiunii.
        // funct3/funct7 aleg operatia exacta.
        case (alu_op)
            3'b000: alu_ctrl = 4'b0010; // Load/Store/JALR -> ADD
            3'b001: alu_ctrl = 4'b0110; // Branch -> SUB

            3'b010: begin // R-Type
                // Pentru R-type operandul B vine din registru.
                case (funct3)
                    3'b000: alu_ctrl = funct7_5 ? 4'b0110 : 4'b0010; // SUB / ADD
                    3'b001: alu_ctrl = 4'b0100; // SLL
                    3'b010: alu_ctrl = 4'b1000; // SLT
                    3'b011: alu_ctrl = 4'b1001; // SLTU
                    3'b100: alu_ctrl = 4'b0011; // XOR
                    3'b101: alu_ctrl = funct7_5 ? 4'b0111 : 4'b0101; // SRA / SRL
                    3'b110: alu_ctrl = 4'b0001; // OR
                    3'b111: alu_ctrl = 4'b0000; // AND
                    default: alu_ctrl = 4'b0010; // fallback intern; exceptiile se detecteaza in control_unit
                endcase
            end

            3'b011: begin // I-Type Arithmetic / Shift
                // Pentru I-type operandul B este imediatul extins.
                case (funct3)
                    3'b000: alu_ctrl = 4'b0010; // ADDI
                    3'b001: alu_ctrl = 4'b0100; // SLLI
                    3'b010: alu_ctrl = 4'b1000; // SLTI
                    3'b011: alu_ctrl = 4'b1001; // SLTIU
                    3'b100: alu_ctrl = 4'b0011; // XORI
                    3'b101: alu_ctrl = funct7_5 ? 4'b0111 : 4'b0101; // SRAI / SRLI
                    3'b110: alu_ctrl = 4'b0001; // ORI
                    3'b111: alu_ctrl = 4'b0000; // ANDI
                    default: alu_ctrl = 4'b0010; // fallback intern; exceptiile se detecteaza in control_unit
                endcase
            end

            3'b100: begin // R-Type word (RV64I)
                // Operatiile W calculeaza pe 32 biti si ALU-ul extinde rezultatul cu semn.
                case (funct3)
                    3'b000: alu_ctrl = funct7_5 ? 4'b1011 : 4'b1010; // SUBW / ADDW
                    3'b001: alu_ctrl = 4'b1101; // SLLW
                    3'b101: alu_ctrl = funct7_5 ? 4'b1111 : 4'b1110; // SRAW / SRLW
                    default: alu_ctrl = 4'b1010;
                endcase
            end

            3'b101: begin // I-Type word arithmetic / shift (RV64I)
                case (funct3)
                    3'b000: alu_ctrl = 4'b1010; // ADDIW
                    3'b001: alu_ctrl = 4'b1101; // SLLIW
                    3'b101: alu_ctrl = funct7_5 ? 4'b1111 : 4'b1110; // SRAIW / SRLIW
                    default: alu_ctrl = 4'b1010;
                endcase
            end

            // Daca ceva nu e decodat cum trebuie, ADD e o alegere neutra pentru multe adrese.
            default: alu_ctrl = 4'b0010;
        endcase
    end
endmodule
