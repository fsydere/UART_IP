//=============================================================
// UART Transmitter Module
// 8-N-1 format (8 data bits, no parity, 1 stop bit)
//=============================================================
module uart_tx #(
    parameter CLK_FREQ  = 50_000_000,  // System clock frequency (Hz)
    parameter BAUD_RATE = 115200       // UART baud rate
)(
    input  wire       clk,
    input  wire       rst_n,        // Active-low reset
    input  wire       tx_start,     // Pulse to start transmission
    input  wire [7:0] tx_data,      // Data byte to transmit
    output reg        tx,           // Serial output line
    output reg        tx_busy       // High while transmitting
);

    // Clock cycles per bit
    localparam integer BAUD_TICKS = CLK_FREQ / BAUD_RATE;
    localparam integer TICK_W     = $clog2(BAUD_TICKS);

    // FSM states
    localparam IDLE  = 3'd0,
               START = 3'd1,
               DATA  = 3'd2,
               STOP  = 3'd3;

    reg [2:0]          state;
    reg [TICK_W-1:0]   tick_cnt;
    reg [2:0]          bit_idx;
    reg [7:0]          tx_shift;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state    <= IDLE;
            tx       <= 1'b1;     // Idle line is high
            tx_busy  <= 1'b0;
            tick_cnt <= 0;
            bit_idx  <= 0;
            tx_shift <= 8'd0;
        end else begin
            case (state)
                IDLE: begin
                    tx       <= 1'b1;
                    tx_busy  <= 1'b0;
                    tick_cnt <= 0;
                    bit_idx  <= 0;
                    if (tx_start) begin
                        tx_shift <= tx_data;
                        tx_busy  <= 1'b1;
                        state    <= START;
                    end
                end

                START: begin
                    tx <= 1'b0;   // Start bit
                    if (tick_cnt == BAUD_TICKS - 1) begin
                        tick_cnt <= 0;
                        state    <= DATA;
                    end else begin
                        tick_cnt <= tick_cnt + 1'b1;
                    end
                end

                DATA: begin
                    tx <= tx_shift[bit_idx];   // LSB first
                    if (tick_cnt == BAUD_TICKS - 1) begin
                        tick_cnt <= 0;
                        if (bit_idx == 3'd7) begin
                            bit_idx <= 0;
                            state   <= STOP;
                        end else begin
                            bit_idx <= bit_idx + 1'b1;
                        end
                    end else begin
                        tick_cnt <= tick_cnt + 1'b1;
                    end
                end

                STOP: begin
                    tx <= 1'b1;   // Stop bit
                    if (tick_cnt == BAUD_TICKS - 1) begin
                        tick_cnt <= 0;
                        tx_busy  <= 1'b0;
                        state    <= IDLE;
                    end else begin
                        tick_cnt <= tick_cnt + 1'b1;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule
