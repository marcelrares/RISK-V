`timescale 1ns / 1ps

module data_memory #(
    parameter MEM_SIZE = 1024
)(
    input clk,
    input mem_read,
    input mem_write,
    input [2:0] funct3,
    input [63:0] addr,
    input [63:0] write_data,
    output reg [63:0] read_data,
    output wire misaligned_access,
    output wire access_fault
);

    // Memoria de date este vazuta ca o lista de cuvinte de 64 biti
    // Adresa procesorului este pe bytes, dar aici indexam memoria pe cate 8 bytes
    // De asta mai jos folosim addr[63:3], ca sa sarim peste bitii de offset din cuvant.
    reg [63:0] memory [0:MEM_SIZE-1];
    integer i;

    // Latimea indexului se calculeaza dupa marimea memoriei.
    // Daca memoria are doar un element, lasam totusi 1 bit ca sa nu fie vector gol.
    localparam integer ADDR_INDEX_W = (MEM_SIZE <= 1) ? 1 : $clog2(MEM_SIZE);

    initial begin
        // La inceput curatam memoria. E util la simulare, sa nu avem valori X peste tot.
        for (i = 0; i < MEM_SIZE; i = i + 1)
            memory[i] = 64'b0;
    end

    // word_addr este adresa impartita la 8. Practic ne spune in ce cuvant de 64 biti intram.
    wire [60:0] word_addr = addr[63:3];

    // Verificam daca adresa este in zona noastra de memorie. Daca nu, se ridica access fault.
    wire addr_in_range = (word_addr < MEM_SIZE);
    wire [ADDR_INDEX_W-1:0] mem_index = word_addr[ADDR_INDEX_W-1:0];

    // access_active e 1 doar cand chiar avem load sau store. Altfel nu vrem exceptii false.
    wire access_active = mem_read || mem_write;

    // byte_offset arata unde este byte-ul in cuvantul de 64 biti.
    // Pentru LB poate fi 0..7, pentru LH trebuie sa fie par, pentru LW/LWU multiplu de 4 etc.
    wire [2:0] byte_offset = addr[2:0];

    // Daca adresa e buna luam cuvantul din memorie, altfel punem 0 ca sa nu citim aiurea.
    wire [63:0] word_data = addr_in_range ? memory[mem_index] : 64'b0;

    // Masca si payload-ul sunt folosite la store-uri partiale: SB, SH, SW.
    // Ideea e sa pastram restul bitilor din cuvant si sa schimbam doar bucata dorita.
    reg [63:0] write_mask;
    reg [63:0] write_payload;

    // read_value tine bucata extrasa inainte de semn/zero extend.
    reg [63:0] read_value;

    // Accesul este ok numai daca exista o operatie si nu avem exceptii de adresa.
    wire access_ok = access_active && !misaligned_access && !access_fault;

    // Verificarea de aliniere dupa tipul accesului.
    // LB/LBU nu cer aliniere, LH/LHU cer addr[0]=0, LW/LWU cer addr[1:0]=0, LD cere addr[2:0]=0.
    assign misaligned_access =
        access_active && (
            ((funct3 == 3'b001) || (funct3 == 3'b101)) ? addr[0] :
            ((funct3 == 3'b010) || (funct3 == 3'b110)) ? (addr[1:0] != 2'b00) :
            (funct3 == 3'b011) ? (addr[2:0] != 3'b000) :
            1'b0
        );
    assign access_fault = access_active && !addr_in_range;

    always @(posedge clk) begin
        // Scrierea se face sincron pe clock. Daca accesul e gresit, nu modificam memoria.
        if (mem_write && access_ok)
            memory[mem_index] <= (word_data & ~write_mask) | write_payload;
    end

    always @(*) begin
        // Prima data scoatem din cuvant bucata ceruta de funct3.
        // Pentru LW si LWU e aceeasi bucata de 32 biti; difera doar extensia de la final.
        case (funct3)
            3'b000, 3'b100: read_value = (word_data >> {byte_offset, 3'b000}) & 64'h00000000000000FF;
            3'b001, 3'b101: read_value = (word_data >> {byte_offset, 3'b000}) & 64'h000000000000FFFF;
            3'b010, 3'b110: read_value = (word_data >> {byte_offset, 3'b000}) & 64'h00000000FFFFFFFF;
            3'b011:         read_value = word_data;
            default:        read_value = 64'b0;
        endcase

        if (mem_read && access_ok) begin
            // Aici facem extensia corecta pentru load.
            // LB/LH/LW se extind cu semn, LBU/LHU/LWU se extind cu zero, LD ramane direct 64 biti.
            case (funct3)
                3'b000: read_data = {{56{read_value[7]}},  read_value[7:0]};   // LB
                3'b001: read_data = {{48{read_value[15]}}, read_value[15:0]};  // LH
                3'b010: read_data = {{32{read_value[31]}}, read_value[31:0]};  // LW
                3'b011: read_data = read_value;                                 // LD
                3'b100: read_data = {56'b0, read_value[7:0]};                   // LBU
                3'b101: read_data = {48'b0, read_value[15:0]};                  // LHU
                3'b110: read_data = {32'b0, read_value[31:0]};                  // LWU
                default: read_data = 64'b0;
            endcase
        end else begin
            // Cand nu citim, sau accesul e invalid, iesirea e 0. Exceptia se trateaza mai sus in pipeline.
            read_data = 64'b0;
        end
    end

    always @(*) begin
        // Valori implicite, ca sa nu se infereze latch-uri daca nu intra niciun case.
        write_mask = 64'b0;
        write_payload = 64'b0;

        case (funct3)
            3'b000: begin // SB
                // Scriem doar byte-ul ales de offset.
                write_mask = 64'h00000000000000FF << {byte_offset, 3'b000};
                write_payload = ({56'b0, write_data[7:0]}) << {byte_offset, 3'b000};
            end
            3'b001: begin // SH
                // Scriem jumatate de cuvant, adica 16 biti.
                write_mask = 64'h000000000000FFFF << {byte_offset, 3'b000};
                write_payload = ({48'b0, write_data[15:0]}) << {byte_offset, 3'b000};
            end
            3'b010: begin // SW
                // Scriem 32 biti. Pentru RV64 asta ramane un store word normal.
                write_mask = 64'h00000000FFFFFFFF << {byte_offset, 3'b000};
                write_payload = ({32'b0, write_data[31:0]}) << {byte_offset, 3'b000};
            end
            3'b011: begin // SD
                // Scriem tot cuvantul de 64 biti, deci masca e plina.
                write_mask = 64'hFFFFFFFFFFFFFFFF;
                write_payload = write_data;
            end
            default: begin
                // Pentru funct3 invalid nu pregatim nici o scriere.
                write_mask = 64'b0;
                write_payload = 64'b0;
            end
        endcase
    end

endmodule
