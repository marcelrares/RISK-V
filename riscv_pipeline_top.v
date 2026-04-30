`timescale 1ns / 1ps

module riscv_pipeline_top(
    input clk, 
    input reset
);
    // Top-level-ul leaga toate modulele pipeline-ului.
    // Aici nu se face multa logica grea, dar se conecteaza PC, registrele pipeline,
    // controlul, ALU, memoria si partea de exceptii.

    // Adresa la care sare procesorul cand apare o exceptie.
    localparam [63:0] TRAP_VECTOR                 = 64'h0000000000000080;

    // Coduri simple pentru cauzele de exceptie. Sunt puse pe 64 biti ca niste CSR-uri simplificate.
    localparam [63:0] EXC_INSTR_ADDR_MISALIGNED = 64'd0;
    localparam [63:0] EXC_INSTR_ACCESS_FAULT    = 64'd1;
    localparam [63:0] EXC_ILLEGAL_INSTRUCTION   = 64'd2;
    localparam [63:0] EXC_BREAKPOINT            = 64'd3;
    localparam [63:0] EXC_LOAD_ADDR_MISALIGNED  = 64'd4;
    localparam [63:0] EXC_LOAD_ACCESS_FAULT     = 64'd5;
    localparam [63:0] EXC_STORE_ADDR_MISALIGNED = 64'd6;
    localparam [63:0] EXC_STORE_ACCESS_FAULT    = 64'd7;
    localparam [63:0] EXC_ECALL_MMODE           = 64'd11;

    // --- FIRE DE CONEXIUNE (WIRES) ---
    // IF
    wire [63:0] pc, if_pc_plus4, next_pc, ex_branch_target;
    wire [31:0] if_instr;
    wire if_instr_addr_misaligned, if_instr_access_fault;
    wire pc_write, if_id_write, stall, ex_take_branch, trap_taken, mret_taken, pipeline_flush;
    wire [63:0] trap_target, mret_target, trap_epc, trap_cause;
    wire trap_valid;
    wire if_exception_valid, id_exception_valid, mem_exception_valid;
    wire [63:0] if_exception_cause, id_exception_cause, mem_exception_cause;

    // ID
    wire [63:0] id_pc, id_pc_plus4, id_rs1_data, id_rs2_data, id_imm, wb_final_data;
    wire [31:0] id_instr;
    wire [4:0] id_rs1, id_rs2, id_rd;
    wire [2:0] id_alu_op;
    wire id_reg_write, id_mem_to_reg, id_mem_read, id_mem_write, id_alu_src, id_branch, id_jump, id_jalr, id_use_pc, id_use_zero;
    wire id_illegal_instr, id_ecall_instr, id_ebreak_instr, id_mret_instr, id_mret_illegal;

    // EX
    wire [63:0] ex_pc, ex_pc_plus4, ex_rs1_data, ex_rs2_data, ex_imm, alu_in_a_base, alu_in_a, alu_in_b, alu_in_b_temp, ex_alu_result;
    wire [4:0] ex_rs1, ex_rs2, ex_rd;
    wire [3:0] ex_alu_ctrl_sig;
    wire [2:0] ex_funct3;
    wire [2:0] ex_alu_op;
    wire [1:0] forward_a, forward_b;
    wire ex_reg_write, ex_mem_to_reg, ex_mem_read, ex_mem_write, ex_alu_src, ex_branch, ex_jump, ex_jalr, ex_zero, ex_funct7_5, ex_use_pc, ex_use_zero;
    wire ex_branch_eq, ex_branch_lt, ex_branch_ltu, ex_branch_taken;

    // MEM
    wire [63:0] mem_alu_result, mem_rs2_data, mem_pc_plus4, mem_read_data;
    wire [2:0] mem_funct3;
    wire [4:0] mem_rd;
    wire mem_reg_write, mem_mem_to_reg, mem_mem_read, mem_mem_write, mem_jump;
    wire mem_addr_misaligned, mem_access_fault;

    // WB
    wire [63:0] wb_alu_result, wb_read_data, wb_pc_plus4;
    wire [4:0] wb_rd;
    wire wb_reg_write, wb_mem_to_reg, wb_jump;
    reg [63:0] pc_reg;

    // ==========================================
    // FETCH
    // ==========================================
    // PC+4 este urmatoarea instructiune normala, daca nu apare branch/jump/trap.
    assign if_pc_plus4 = pc + 4;

    // Daca EX decide branch sau jump, PC-ul urmator vine din target-ul calculat in EX.
    assign next_pc = ex_take_branch ? ex_branch_target : if_pc_plus4;

    // Flush-ul sterge instructiunile care nu mai sunt corecte dupa schimbarea fluxului.
    assign pipeline_flush = ex_take_branch || trap_taken || mret_taken;

    // Exceptiile din IF sunt valide doar daca nu suntem deja pe alta redirectionare mai importanta.
    assign if_exception_valid = (if_instr_addr_misaligned || if_instr_access_fault) && !ex_take_branch && !mret_taken;
    assign if_exception_cause = if_instr_addr_misaligned ? EXC_INSTR_ADDR_MISALIGNED : EXC_INSTR_ACCESS_FAULT;

    // MRET se accepta numai daca exista un trap salvat si pipeline-ul nu este blocat.
    assign mret_taken = id_mret_instr && trap_valid && !stall && !trap_taken && !ex_take_branch;

    always @(posedge clk) begin
        if (reset)
            // La reset pornim de la adresa 0.
            pc_reg <= 0;
        else if (trap_taken)
            // Exceptia are prioritate si trimite PC-ul la handler.
            pc_reg <= trap_target;
        else if (mret_taken)
            // MRET intoarce PC-ul la adresa salvata in exception_unit.
            pc_reg <= mret_target;
        else if (pc_write)
            // Daca hazard unit permite, PC-ul avanseaza normal sau spre branch target.
            pc_reg <= next_pc;
    end
    assign pc = pc_reg;

    instruction_memory #(
        .MEM_SIZE(1028),
        .TRAP_VECTOR(TRAP_VECTOR)
    ) imem(
        .pc(pc),
        .instr(if_instr),
        .instr_addr_misaligned(if_instr_addr_misaligned),
        .instr_access_fault(if_instr_access_fault)
    );

    pipe_reg_if_id reg1(
        .clk(clk),
        .reset(reset),
        .flush(pipeline_flush),
        .write_en(if_id_write),
        .if_pc(pc),
        .if_pc_plus4(if_pc_plus4),
        .if_instr(if_instr),
        .id_pc(id_pc),
        .id_pc_plus4(id_pc_plus4),
        .id_instr(id_instr)
    );

    // ==========================================
    // DECODE
    // ==========================================
    // Extragem registrele sursa si destinatie direct din instructiunea din ID.
    assign id_rs1 = id_instr[19:15]; 
    assign id_rs2 = id_instr[24:20]; 
    assign id_rd = id_instr[11:7];

    register_file rf(
        .clk(clk),
        .reg_write(wb_reg_write),
        .rs1(id_rs1),
        .rs2(id_rs2),
        .rd(wb_rd),
        .write_data(wb_final_data),
        .read_data1(id_rs1_data),
        .read_data2(id_rs2_data)
    );

    imm_generator imm_g(
        .instr(id_instr),
        .imm_ext(id_imm)
    );

    control_unit cu(
        .instr(id_instr),
        .reg_write(id_reg_write),
        .mem_to_reg(id_mem_to_reg),
        .mem_read(id_mem_read),
        .mem_write(id_mem_write),
        .alu_src(id_alu_src),
        .branch(id_branch),
        .jump(id_jump),
        .jalr(id_jalr),
        .use_pc(id_use_pc),
        .use_zero(id_use_zero),
        .alu_op(id_alu_op),
        .illegal_instr(id_illegal_instr),
        .ecall_instr(id_ecall_instr),
        .ebreak_instr(id_ebreak_instr),
        .mret_instr(id_mret_instr)
    );
    assign id_mret_illegal = id_mret_instr && !trap_valid;

    // Exceptiile din decode includ instructiune ilegala si instructiuni SYSTEM simple.
    assign id_exception_valid = (id_illegal_instr || id_mret_illegal || id_ecall_instr || id_ebreak_instr) && !ex_take_branch;
    assign id_exception_cause = (id_illegal_instr || id_mret_illegal) ? EXC_ILLEGAL_INSTRUCTION :
                                id_ebreak_instr ? EXC_BREAKPOINT :
                                EXC_ECALL_MMODE;

    hazard_detection hd(
        .id_rs1(id_rs1),
        .id_rs2(id_rs2),
        .ex_rd(ex_rd),
        .ex_mem_read(ex_mem_read),
        .pc_write(pc_write),
        .if_id_write(if_id_write),
        .stall(stall)
    );

    pipe_reg_id_ex reg2(
        .clk(clk),
        .reset(reset),
        .stall(stall),
        .flush(pipeline_flush),
        .id_pc(id_pc),
        .id_pc_plus4(id_pc_plus4),
        .id_rs1_data(id_rs1_data),
        .id_rs2_data(id_rs2_data),
        .id_imm(id_imm),
        .id_rs1(id_rs1),
        .id_rs2(id_rs2),
        .id_rd(id_rd),
        .id_funct3(id_instr[14:12]),
        .id_funct7_5(id_instr[30]),
        .id_alu_op(id_alu_op),
        .id_reg_write(id_reg_write),
        .id_mem_to_reg(id_mem_to_reg),
        .id_mem_read(id_mem_read),
        .id_mem_write(id_mem_write),
        .id_alu_src(id_alu_src),
        .id_branch(id_branch),
        .id_jump(id_jump),
        .id_jalr(id_jalr),
        .id_use_pc(id_use_pc),
        .id_use_zero(id_use_zero),
        .ex_pc(ex_pc),
        .ex_pc_plus4(ex_pc_plus4),
        .ex_rs1_data(ex_rs1_data),
        .ex_rs2_data(ex_rs2_data),
        .ex_imm(ex_imm),
        .ex_rs1(ex_rs1),
        .ex_rs2(ex_rs2),
        .ex_rd(ex_rd),
        .ex_funct3(ex_funct3),
        .ex_funct7_5(ex_funct7_5),
        .ex_alu_op(ex_alu_op),
        .ex_reg_write(ex_reg_write),
        .ex_mem_to_reg(ex_mem_to_reg),
        .ex_mem_read(ex_mem_read),
        .ex_mem_write(ex_mem_write),
        .ex_alu_src(ex_alu_src),
        .ex_branch(ex_branch),
        .ex_jump(ex_jump),
        .ex_jalr(ex_jalr),
        .ex_use_pc(ex_use_pc),
        .ex_use_zero(ex_use_zero)
    );

    // ==========================================
    // EXECUTE
    // ==========================================
    // Mux-urile de forwarding aleg operandul cel mai nou pentru ALU.
    assign alu_in_a_base = (forward_a == 2'b10) ? mem_alu_result : (forward_a == 2'b01) ? wb_final_data : ex_rs1_data;
    assign alu_in_b_temp = (forward_b == 2'b10) ? mem_alu_result : (forward_b == 2'b01) ? wb_final_data : ex_rs2_data;

    // Unele instructiuni folosesc PC sau 0 ca operand A, de exemplu AUIPC si LUI.
    assign alu_in_a = ex_use_pc ? ex_pc : (ex_use_zero ? 64'b0 : alu_in_a_base);

    // Operandul B vine fie din imediat, fie din registrul rs2 deja forwardat.
    assign alu_in_b = ex_alu_src ? ex_imm : alu_in_b_temp;

    alu_control ac(
        .alu_op(ex_alu_op),
        .funct3(ex_funct3),
        .funct7_5(ex_funct7_5),
        .alu_ctrl(ex_alu_ctrl_sig)
    );

    alu main_alu(
        .a(alu_in_a),
        .b(alu_in_b),
        .alu_control(ex_alu_ctrl_sig),
        .result(ex_alu_result),
        .zero(ex_zero)
    );
    
    // Comparatiile de branch se fac separat, ca sa putem sustine BEQ/BNE/BLT/BGE/BLTU/BGEU.
    assign ex_branch_eq = (alu_in_a_base == alu_in_b_temp);
    assign ex_branch_lt = ($signed(alu_in_a_base) < $signed(alu_in_b_temp));
    assign ex_branch_ltu = (alu_in_a_base < alu_in_b_temp);
    assign ex_branch_taken = ex_branch && (
        ((ex_funct3 == 3'b000) && ex_branch_eq)  ||
        ((ex_funct3 == 3'b001) && !ex_branch_eq) ||
        ((ex_funct3 == 3'b100) && ex_branch_lt)  ||
        ((ex_funct3 == 3'b101) && !ex_branch_lt) ||
        ((ex_funct3 == 3'b110) && ex_branch_ltu) ||
        ((ex_funct3 == 3'b111) && !ex_branch_ltu)
    );

    // Pentru JALR, bitul 0 al target-ului trebuie curatat conform RISC-V.
    assign ex_branch_target = ex_jalr ? (ex_alu_result & ~64'd1) : (ex_pc + ex_imm);
    assign ex_take_branch = ex_branch_taken || ex_jump;

    exception_unit #(
        .TRAP_VECTOR(TRAP_VECTOR)
    ) exc(
        .clk(clk),
        .reset(reset),
        .mret_taken(mret_taken),
        .if_exc_valid(if_exception_valid),
        .if_exc_pc(pc),
        .if_exc_cause(if_exception_cause),
        .id_exc_valid(id_exception_valid),
        .id_exc_pc(id_pc),
        .id_exc_cause(id_exception_cause),
        .mem_exc_valid(mem_exception_valid),
        .mem_exc_pc(mem_pc_plus4 - 64'd4),
        .mem_exc_cause(mem_exception_cause),
        .trap_taken(trap_taken),
        .trap_target(trap_target),
        .return_target(mret_target),
        .valid(trap_valid),
        .epc(trap_epc),
        .cause(trap_cause)
    );

    forwarding_unit fu(
        .ex_rs1(ex_rs1),
        .ex_rs2(ex_rs2),
        .mem_rd(mem_rd),
        .mem_reg_write(mem_reg_write),
        .wb_rd(wb_rd),
        .wb_reg_write(wb_reg_write),
        .forward_a(forward_a),
        .forward_b(forward_b)
    );

    pipe_reg_ex_mem reg3(
        .clk(clk),
        .reset(reset),
        .flush(mem_exception_valid),
        .ex_alu_result(ex_alu_result),
        .ex_rs2_data(alu_in_b_temp),
        .ex_pc_plus4(ex_pc_plus4),
        .ex_funct3(ex_funct3),
        .ex_rd(ex_rd),
        .ex_reg_write(ex_reg_write),
        .ex_mem_to_reg(ex_mem_to_reg),
        .ex_mem_read(ex_mem_read),
        .ex_mem_write(ex_mem_write),
        .ex_jump(ex_jump),
        .mem_alu_result(mem_alu_result),
        .mem_rs2_data(mem_rs2_data),
        .mem_pc_plus4(mem_pc_plus4),
        .mem_funct3(mem_funct3),
        .mem_rd(mem_rd),
        .mem_reg_write(mem_reg_write),
        .mem_mem_to_reg(mem_mem_to_reg),
        .mem_mem_read(mem_mem_read),
        .mem_mem_write(mem_mem_write),
        .mem_jump(mem_jump)
    );

    // ==========================================
    // MEMORY
    // ==========================================
    data_memory dmem(
        .clk(clk),
        .mem_read(mem_mem_read),
        .mem_write(mem_mem_write),
        .funct3(mem_funct3),
        .addr(mem_alu_result),
        .write_data(mem_rs2_data),
        .read_data(mem_read_data),
        .misaligned_access(mem_addr_misaligned),
        .access_fault(mem_access_fault)
    );

    // Memoria poate semnala acces nealiniat sau in afara zonei.
    assign mem_exception_valid = mem_addr_misaligned || mem_access_fault;

    // Cauza difera intre load si store, chiar daca sursa e aceeasi memorie.
    assign mem_exception_cause = mem_mem_write ?
        (mem_addr_misaligned ? EXC_STORE_ADDR_MISALIGNED : EXC_STORE_ACCESS_FAULT) :
        (mem_addr_misaligned ? EXC_LOAD_ADDR_MISALIGNED : EXC_LOAD_ACCESS_FAULT);

    pipe_reg_mem_wb reg4(
        .clk(clk),
        .reset(reset),
        .flush(mem_exception_valid),
        .mem_alu_result(mem_alu_result),
        .mem_read_data(mem_read_data),
        .mem_pc_plus4(mem_pc_plus4),
        .mem_rd(mem_rd),
        .mem_reg_write(mem_reg_write),
        .mem_mem_to_reg(mem_mem_to_reg),
        .mem_jump(mem_jump),
        .wb_alu_result(wb_alu_result),
        .wb_read_data(wb_read_data),
        .wb_pc_plus4(wb_pc_plus4),
        .wb_rd(wb_rd),
        .wb_reg_write(wb_reg_write),
        .wb_mem_to_reg(wb_mem_to_reg),
        .wb_jump(wb_jump)
    );

    // ==========================================
    // WRITE BACK
    // ==========================================
    // Selectam valoarea care se scrie inapoi in registru.
    // Pentru jump se scrie PC+4, pentru load se scrie memoria, altfel rezultatul ALU.
    assign wb_final_data = wb_jump ? wb_pc_plus4 : (wb_mem_to_reg ? wb_read_data : wb_alu_result);

`ifndef SYNTHESIS
    // Blocuri doar pentru simulare. Verifica niste proprietati simple de pipeline,
    // gen stall-ul sa tina PC/IF-ID pe loc si flush-ul sa curete registrele.
    reg dbg_prev_valid;
    reg dbg_prev_stall;
    reg dbg_prev_flush;
    reg [63:0] dbg_prev_pc;
    reg [63:0] dbg_prev_id_pc;
    reg [63:0] dbg_prev_id_pc_plus4;
    reg [31:0] dbg_prev_id_instr;

    always @(posedge clk) begin
        if (reset) begin
            dbg_prev_valid <= 1'b0;
            dbg_prev_stall <= 1'b0;
            dbg_prev_flush <= 1'b0;
            dbg_prev_pc <= 64'b0;
            dbg_prev_id_pc <= 64'b0;
            dbg_prev_id_pc_plus4 <= 64'b0;
            dbg_prev_id_instr <= 32'b0;
        end else begin
            if (dbg_prev_valid && dbg_prev_stall && !dbg_prev_flush) begin
                // Daca am avut stall ciclul trecut, PC si IF/ID trebuiau sa ramana la fel.
                if ((pc !== dbg_prev_pc) || (id_pc !== dbg_prev_id_pc) ||
                    (id_pc_plus4 !== dbg_prev_id_pc_plus4) || (id_instr !== dbg_prev_id_instr))
                    $fatal(1, "STALL assertion failed: PC/IF-ID changed while stall was active.");
            end

            if (dbg_prev_valid && dbg_prev_flush) begin
                // Dupa flush, IF/ID si ID/EX trebuie sa arate ca un NOP curat.
                if ((id_pc !== 64'b0) || (id_pc_plus4 !== 64'b0) || (id_instr !== 32'h00000013) ||
                    (ex_pc !== 64'b0) || (ex_pc_plus4 !== 64'b0) ||
                    (ex_rs1_data !== 64'b0) || (ex_rs2_data !== 64'b0) || (ex_imm !== 64'b0) ||
                    (ex_rs1 !== 5'b0) || (ex_rs2 !== 5'b0) || (ex_rd !== 5'b0) ||
                    (ex_funct3 !== 3'b0) || (ex_funct7_5 !== 1'b0) || (ex_alu_op !== 3'b0) ||
                    (ex_reg_write !== 1'b0) || (ex_mem_to_reg !== 1'b0) ||
                    (ex_mem_read !== 1'b0) || (ex_mem_write !== 1'b0) ||
                    (ex_alu_src !== 1'b0) || (ex_branch !== 1'b0) ||
                    (ex_jump !== 1'b0) || (ex_jalr !== 1'b0) ||
                    (ex_use_pc !== 1'b0) || (ex_use_zero !== 1'b0))
                    $fatal(1, "FLUSH assertion failed: IF/ID or ID/EX did not become a clean NOP.");
            end

            dbg_prev_valid <= 1'b1;
            dbg_prev_stall <= stall;
            dbg_prev_flush <= pipeline_flush;
            dbg_prev_pc <= pc;
            dbg_prev_id_pc <= id_pc;
            dbg_prev_id_pc_plus4 <= id_pc_plus4;
            dbg_prev_id_instr <= id_instr;
        end
    end
`endif

endmodule
