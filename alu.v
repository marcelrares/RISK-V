`timescale 1ns / 1ps

module alu(
    input  [63:0] a, b,
    input  [3:0]  alu_control,
    output reg [63:0] result,
    output zero
);

    wire [31:0] addw_result = a[31:0] + b[31:0];
    wire [31:0] subw_result = a[31:0] - b[31:0];
    wire [31:0] sllw_result = a[31:0] << b[4:0];
    wire [31:0] srlw_result = a[31:0] >> b[4:0];
    wire signed [31:0] signed_word_a = a[31:0];
    wire [31:0] sraw_result = signed_word_a >>> b[4:0];

    // zero este folosit mai ales la branch-uri de egalitate.
    // L-am legat de operatia SUB, ca sa nu indice zero si la alte operatii unde nu ne trebuie.
    assign zero = (result == 64'b0) && (alu_control == 4'b0110);

    always @(*) begin
        // ALU-ul e combinational: cand se schimba intrarile, rezultatul se schimba imediat.
        // Codurile de control vin din alu_control.v.
        case (alu_control)
            4'b0000: result = a & b;                             // AND
            4'b0001: result = a | b;                             // OR
            4'b0010: result = a + b;                             // ADD
            4'b0011: result = a ^ b;                             // XOR
            4'b0100: result = a << b[5:0];                       // SLL
            4'b0101: result = a >> b[5:0];                       // SRL
            4'b0110: result = a - b;                             // SUB
            4'b0111: result = $signed(a) >>> b[5:0];             // SRA
            // SLT compara cu semn, SLTU compara fara semn.
            4'b1000: result = ($signed(a) < $signed(b)) ? 64'd1 : 64'd0; // SLT
            4'b1001: result = (a < b) ? 64'd1 : 64'd0;           // SLTU
            4'b1100: result = ~(a | b);                          // NOR
            4'b1010: result = {{32{addw_result[31]}}, addw_result}; // ADDW/ADDIW
            4'b1011: result = {{32{subw_result[31]}}, subw_result}; // SUBW
            4'b1101: result = {{32{sllw_result[31]}}, sllw_result}; // SLLW/SLLIW
            4'b1110: result = {{32{srlw_result[31]}}, srlw_result}; // SRLW/SRLIW
            4'b1111: result = {{32{sraw_result[31]}}, sraw_result}; // SRAW/SRAIW
            // Default-ul tine iesirea intr-o stare cunoscuta daca apare un cod necunoscut.
            default: result = 64'b0;
        endcase
    end
endmodule
