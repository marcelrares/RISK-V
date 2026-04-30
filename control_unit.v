`timescale 1ns / 1ps

module control_unit(
    input [31:0] instr,
    output reg reg_write, mem_to_reg, mem_read, mem_write, alu_src, branch, jump, jalr,
    output reg use_pc, use_zero,
    output reg [2:0] alu_op,
    output reg illegal_instr,
    output reg ecall_instr,
    output reg ebreak_instr,
    output reg mret_instr
);
    // Scoatem campurile importante din instructiune.
    // Control unit-ul nu executa nimic, doar decide ce semnale trebuie pornite mai departe in pipeline.
    wire [6:0] opcode = instr[6:0];
    wire [2:0] funct3 = instr[14:12];
    wire [6:0] funct7 = instr[31:25];
    wire [5:0] funct6 = instr[31:26];

    always @(*) begin
        // Punem toate semnalele pe 0 la inceput. Asa evitam latch-uri si porniri ramase din alt caz.
        {reg_write, mem_to_reg, mem_read, mem_write, alu_src, branch, jump, jalr, use_pc, use_zero} = 10'b0;
        alu_op = 3'b000;
        illegal_instr = 1'b0;
        ecall_instr = 1'b0;
        ebreak_instr = 1'b0;
        mret_instr = 1'b0;

        case (opcode)
            7'b0110011: begin // R-Type ALU
                // Instructiuni gen ADD, SUB, AND, OR etc. Rezultatul se scrie in registru
                reg_write = 1'b1;
                alu_op = 3'b010;

                // Verificam funct7, fiindca unele combinatii nu exista
                case (funct3)
                    3'b000: if ((funct7 != 7'b0000000) && (funct7 != 7'b0100000)) illegal_instr = 1'b1;
                    3'b001, 3'b010, 3'b011, 3'b100, 3'b110, 3'b111:
                        if (funct7 != 7'b0000000) illegal_instr = 1'b1;
                    3'b101: if ((funct7 != 7'b0000000) && (funct7 != 7'b0100000)) illegal_instr = 1'b1;
                    default: illegal_instr = 1'b1;
                endcase
            end

            7'b0010011: begin // I-Type Arithmetic / Shift
                // Instructiuni cu imediat: ADDI, SLTI, XORI, shift-uri etc.
                // ALU primeste operandul B din imediat, nu din rs2.
                reg_write = 1'b1;
                alu_src = 1'b1;
                alu_op = 3'b011;

                // Pentru shift imediat, funct6 trebuie sa fie corect.
                // Altfel ar insemna o codare neacceptata.
                case (funct3)
                    3'b000, 3'b010, 3'b011, 3'b100, 3'b110, 3'b111: illegal_instr = 1'b0;
                    3'b001: if (funct6 != 6'b000000) illegal_instr = 1'b1; // SLLI
                    3'b101: if ((funct6 != 6'b000000) && (funct6 != 6'b010000)) illegal_instr = 1'b1; // SRLI/SRAI
                    default: illegal_instr = 1'b1;
                endcase
            end

            7'b0111011: begin // R-Type word ALU (RV64I)
                // Operatii pe 32 biti: rezultatul low word este extins cu semn la 64 biti.
                reg_write = 1'b1;
                alu_op = 3'b100;

                case (funct3)
                    3'b000: if ((funct7 != 7'b0000000) && (funct7 != 7'b0100000)) illegal_instr = 1'b1; // ADDW/SUBW
                    3'b001: if (funct7 != 7'b0000000) illegal_instr = 1'b1; // SLLW
                    3'b101: if ((funct7 != 7'b0000000) && (funct7 != 7'b0100000)) illegal_instr = 1'b1; // SRLW/SRAW
                    default: illegal_instr = 1'b1;
                endcase
            end

            7'b0011011: begin // I-Type word arithmetic / shift (RV64I)
                // ADDIW si shift-urile imediate pe word folosesc tot sign-extend pe 32 biti.
                reg_write = 1'b1;
                alu_src = 1'b1;
                alu_op = 3'b101;

                case (funct3)
                    3'b000: illegal_instr = 1'b0; // ADDIW
                    3'b001: if (funct7 != 7'b0000000) illegal_instr = 1'b1; // SLLIW
                    3'b101: if ((funct7 != 7'b0000000) && (funct7 != 7'b0100000)) illegal_instr = 1'b1; // SRLIW/SRAIW
                    default: illegal_instr = 1'b1;
                endcase
            end

            7'b0000011: begin // Load family
                // Load-uri: adresa se calculeaza cu baza + imediat, apoi citim din memoria de date.
                // LWU, adica funct3=110, care face zero-extend pe 32 biti.
                if ((funct3 == 3'b000) || (funct3 == 3'b001) || (funct3 == 3'b010) ||
                    (funct3 == 3'b011) || (funct3 == 3'b100) || (funct3 == 3'b101) ||
                    (funct3 == 3'b110)) begin
                    reg_write = 1'b1;
                    mem_read = 1'b1;
                    mem_to_reg = 1'b1;
                    alu_src = 1'b1;
                    alu_op = 3'b000;
                end else begin
                    illegal_instr = 1'b1;
                end
            end

            7'b0100011: begin // Store family
                // Store-uri: nu scriem registru, doar memoria.
                // ALU calculeaza adresa tot cu baza + offset.
                if ((funct3 == 3'b000) || (funct3 == 3'b001) || (funct3 == 3'b010) || (funct3 == 3'b011)) begin
                    mem_write = 1'b1;
                    alu_src = 1'b1;
                    alu_op = 3'b000;
                end else begin
                    illegal_instr = 1'b1;
                end
            end

            7'b1100011: begin // Branch family
                // Branch-urile nu scriu registru. Ele doar compara doua registre in EX.
                case (funct3)
                    3'b000, 3'b001, 3'b100, 3'b101, 3'b110, 3'b111: begin
                        branch = 1'b1;
                        alu_op = 3'b001;
                    end
                    default: illegal_instr = 1'b1;
                endcase
            end

            7'b0010111: begin // AUIPC
                // AUIPC face PC + imediat si scrie rezultatul in rd.
                reg_write = 1'b1;
                alu_src = 1'b1;
                use_pc = 1'b1;
                alu_op = 3'b000;
            end

            7'b0110111: begin // LUI
                // LUI pune imediatul sus in registru. Aici il facem ca 0 + imediat.
                reg_write = 1'b1;
                alu_src = 1'b1;
                use_zero = 1'b1;
                alu_op = 3'b000;
            end

            7'b1101111: begin // JAL
                // JAL sare relativ la PC si scrie PC+4 in rd.
                jump = 1'b1;
                reg_write = 1'b1;
            end

            7'b1100111: begin // JALR
                // JALR sare la rs1 + imediat. Este valid doar cu funct3=000.
                if (funct3 == 3'b000) begin
                    jump = 1'b1;
                    jalr = 1'b1;
                    reg_write = 1'b1;
                    alu_src = 1'b1;
                    alu_op = 3'b000;
                end else begin
                    illegal_instr = 1'b1;
                end
            end

            7'b1110011: begin // SYSTEM
                // tratez doar ECALL, EBREAK si MRET
                // CSR-uri mai generale nu le implementez
                case (instr)
                    32'h00000073: ecall_instr = 1'b1;  // ECALL
                    32'h00100073: ebreak_instr = 1'b1; // EBREAK
                    32'h30200073: mret_instr = 1'b1;   // MRET
                    default: illegal_instr = 1'b1;
                endcase
            end

            default: illegal_instr = 1'b1;
        endcase

        if (illegal_instr) begin
            // Daca instructiunea e ilegala, oprim toate efectele laterale
            // Adica nu vrem sa scrie registre sau memorie din greseala
            {reg_write, mem_to_reg, mem_read, mem_write, alu_src, branch, jump, jalr, use_pc, use_zero} = 10'b0;
            alu_op = 3'b000;
            ecall_instr = 1'b0;
            ebreak_instr = 1'b0;
            mret_instr = 1'b0;
        end
    end
endmodule
