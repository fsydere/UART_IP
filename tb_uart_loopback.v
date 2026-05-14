//=============================================================
// Testbench: uart_loopback
// Sends a few bytes into rx and checks that they come back on tx.
// Uses a small/fast baud setting so the simulation runs quickly.
//=============================================================
`timescale 1ns/1ps

module tb_uart_loopback;

    // Use a small ratio so the sim runs fast: 1 MHz clk / 100k baud => 10 ticks/bit
    localparam CLK_FREQ  = 1_000_000;
    localparam BAUD_RATE = 100_000;
    localparam integer BIT_NS = 1_000_000_000 / BAUD_RATE;  // 10000 ns/bit

    reg clk = 0;
    reg rst_n = 0;
    reg rx = 1'b1;
    wire tx;
    wire rx_frame_err;

    // 1 MHz clock => 1000 ns period
    always #500 clk = ~clk;

    uart_loopback #(
        .CLK_FREQ (CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) dut (
        .clk(clk), .rst_n(rst_n),
        .rx(rx), .tx(tx),
        .rx_frame_err(rx_frame_err)
    );

    // Drive a byte onto rx
    task send_byte(input [7:0] b);
        integer i;
        begin
            rx = 1'b0;                    // start bit
            #(BIT_NS);
            for (i = 0; i < 8; i = i + 1) begin
                rx = b[i];                // LSB first
                #(BIT_NS);
            end
            rx = 1'b1;                    // stop bit
            #(BIT_NS);
        end
    endtask

    // Capture a byte from tx (waits for start bit)
    task recv_byte(output [7:0] b);
        integer i;
        begin
            @(negedge tx);                // start bit edge
            #(BIT_NS + BIT_NS/2);         // skip start, align to mid of bit0
            for (i = 0; i < 8; i = i + 1) begin
                b[i] = tx;
                #(BIT_NS);
            end
        end
    endtask

    reg [7:0] got;
    integer errors = 0;

    initial begin
        $dumpfile("uart_loopback.vcd");
        $dumpvars(0, tb_uart_loopback);

        #2000 rst_n = 1'b1;
        #2000;

        // Send a few bytes back-to-back-ish and verify
        fork
            begin : sender
                send_byte(8'h55);
                send_byte(8'hA3);
                send_byte(8'h00);
                send_byte(8'hFF);
                send_byte(8'h7E);
            end
            begin : receiver
                recv_byte(got);
                $display("[%0t] RX-> got 0x%02h (expect 0x55)", $time, got);
                if (got !== 8'h55) errors = errors + 1;

                recv_byte(got);
                $display("[%0t] RX-> got 0x%02h (expect 0xA3)", $time, got);
                if (got !== 8'hA3) errors = errors + 1;

                recv_byte(got);
                $display("[%0t] RX-> got 0x%02h (expect 0x00)", $time, got);
                if (got !== 8'h00) errors = errors + 1;

                recv_byte(got);
                $display("[%0t] RX-> got 0x%02h (expect 0xFF)", $time, got);
                if (got !== 8'hFF) errors = errors + 1;

                recv_byte(got);
                $display("[%0t] RX-> got 0x%02h (expect 0x7E)", $time, got);
                if (got !== 8'h7E) errors = errors + 1;
            end
        join

        #50000;
        if (errors == 0)
            $display("\n*** TEST PASSED: all bytes looped back correctly ***");
        else
            $display("\n*** TEST FAILED: %0d mismatches ***", errors);

        $finish;
    end

    initial begin
        #50_000_000;   // 50 ms safety timeout
        $display("TIMEOUT");
        $finish;
    end

endmodule
