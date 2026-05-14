//=============================================================
// UART Loopback Top Module
// Receives a byte and immediately retransmits it.
// A small 1-byte holding register handles the case where a
// new byte arrives while TX is still busy with the previous
// one (it will be queued and sent next).
//=============================================================
module uart_loopback #(
    parameter CLK_FREQ  = 50_000_000,
    parameter BAUD_RATE = 115200
)(
    input  wire clk,
    input  wire rst_n,
    input  wire rx,         // Serial input from external device
    output wire tx,         // Serial output to external device
    output wire rx_frame_err
);

    // Internal signals
    wire [7:0] rx_data;
    wire       rx_valid;
    wire       tx_busy;

    // Holding register & control
    reg [7:0] tx_data;
    reg       tx_start;
    reg       pending;       // A byte is waiting to be transmitted
    reg [7:0] pending_data;

    // Receiver instance
    uart_rx #(
        .CLK_FREQ (CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) u_rx (
        .clk          (clk),
        .rst_n        (rst_n),
        .rx           (rx),
        .rx_data      (rx_data),
        .rx_valid     (rx_valid),
        .rx_frame_err (rx_frame_err)
    );

    // Transmitter instance
    uart_tx #(
        .CLK_FREQ (CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) u_tx (
        .clk     (clk),
        .rst_n   (rst_n),
        .tx_start(tx_start),
        .tx_data (tx_data),
        .tx      (tx),
        .tx_busy (tx_busy)
    );

    // Loopback control logic
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx_start     <= 1'b0;
            tx_data      <= 8'd0;
            pending      <= 1'b0;
            pending_data <= 8'd0;
        end else begin
            tx_start <= 1'b0;   // default: deassert pulse

            // Capture incoming byte
            if (rx_valid) begin
                if (!tx_busy && !tx_start) begin
                    // TX is free -> send immediately
                    tx_data  <= rx_data;
                    tx_start <= 1'b1;
                end else begin
                    // TX busy -> hold the byte (overwrites any older one)
                    pending      <= 1'b1;
                    pending_data <= rx_data;
                end
            end

            // When TX becomes free, send any pending byte
            if (pending && !tx_busy && !tx_start && !rx_valid) begin
                tx_data  <= pending_data;
                tx_start <= 1'b1;
                pending  <= 1'b0;
            end
        end
    end

endmodule
