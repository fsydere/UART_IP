//=============================================================
// UART Receiver Module
// 8-N-1 format with mid-bit sampling and 2-FF synchronizer
//=============================================================
module uart_rx #(
    parameter CLK_FREQ  = 50_000_000,
    parameter BAUD_RATE = 115200
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rx,           // Serial input line
    output reg  [7:0] rx_data,      // Received byte
    output reg        rx_valid,     // 1-cycle pulse when byte received
    output reg        rx_frame_err  // High if stop bit was not '1'
);

    localparam integer BAUD_TICKS = CLK_FREQ / BAUD_RATE;
    localparam integer HALF_TICKS = BAUD_TICKS / 2;
    localparam integer TICK_W     = $clog2(BAUD_TICKS);

    localparam IDLE  = 3'd0,
               START = 3'd1,
               DATA  = 3'd2,
               STOP  = 3'd3,
               DONE  = 3'd4;

    reg [2:0]        state;
    reg [TICK_W-1:0] tick_cnt;
    reg [2:0]        bit_idx;
    reg [7:0]        rx_shift;

    // 2-FF synchronizer to avoid metastability on async rx input
    reg rx_sync_0, rx_sync_1;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_sync_0 <= 1'b1;
            rx_sync_1 <= 1'b1;
        end else begin
            rx_sync_0 <= rx;
            rx_sync_1 <= rx_sync_0;
        end
    end
    wire rx_in = rx_sync_1;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state        <= IDLE;
            tick_cnt     <= 0;
            bit_idx      <= 0;
            rx_shift     <= 8'd0;
            rx_data      <= 8'd0;
            rx_valid     <= 1'b0;
            rx_frame_err <= 1'b0;
        end else begin
            rx_valid <= 1'b0;   // Default: pulse only for one cycle

            case (state)
                IDLE: begin
                    tick_cnt <= 0;
                    bit_idx  <= 0;
                    if (rx_in == 1'b0) begin   // Start bit detected
                        state <= START;
                    end
                end

                START: begin
                    // Wait half a bit period and re-check that line is still low
                    if (tick_cnt == HALF_TICKS - 1) begin
                        tick_cnt <= 0;
                        if (rx_in == 1'b0) begin
                            state <= DATA;     // Confirmed start bit
                        end else begin
                            state <= IDLE;     // False start (glitch)
                        end
                    end else begin
                        tick_cnt <= tick_cnt + 1'b1;
                    end
                end

                DATA: begin
                    // Sample at the middle of each data bit
                    if (tick_cnt == BAUD_TICKS - 1) begin
                        tick_cnt          <= 0;
                        rx_shift[bit_idx] <= rx_in;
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
                    if (tick_cnt == BAUD_TICKS - 1) begin
                        tick_cnt     <= 0;
                        rx_frame_err <= ~rx_in;   // Should be high
                        rx_data      <= rx_shift;
                        rx_valid     <= 1'b1;
                        state        <= IDLE;
                    end else begin
                        tick_cnt <= tick_cnt + 1'b1;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule
