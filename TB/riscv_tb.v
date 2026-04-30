`timescale 1ns / 1ps

module riscv_tb();
    reg clk;
    reg reset;

    riscv_pipeline_top dut (
        .clk(clk),
        .reset(reset)
    );


    initial begin
        clk = 0;
        forever #5 clk = ~clk; 
    end
    
    initial begin
        reset = 1;
        #20;
        
        // procesorul va Ã®ncepe sÄƒ citeascÄƒ È™i sÄƒ execute programul!
        reset = 0;

        #2000;
        
        $finish;
    end

endmodule
