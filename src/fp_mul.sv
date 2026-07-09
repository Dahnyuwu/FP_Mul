module fp_mul(
// Inputs
    input  logic [15:0] srca,
    input  logic [15:0] srcb,
    input  logic [2:0]  rm,      // modo de redondeo   RNE=0, RTZ=1, RDN=2, RUP=3, RMM=4

// Outputs
    output logic [15:0] result,
    output logic [4:0]  fflags   // {NV, DZ, OF, UF, NX}
);

    logic           ov_;
    logic   [4:0]   zeros_;
    logic           s_a_, s_b_;
    logic   [4:0]   e_a_, e_b_;
    logic   [9:0]   m_a_, m_b_;
    logic   [20:0]  m_r_, m_s_, m_t_;

    assign fflags = 5'b0;

    assign s_a_  = srca[15];
    assign e_a_   = srca[14:10] - 15;
    assign m_a_   = {1'b1, srca[9:0], 10'b0};

    assign s_b_  = srcb[15];
    assign e_b_   = srcb[14:10] - 15;
    assign m_b_   = {1'b1, srcb[9:0], 10'b0};

    assign result[15] = s_a_ ^ s_b_;

    assign result[14:10] = e_a_ + e_b_ + ov_ - zeros_;


    assign m_t_ = {1'b1, m_a_} * {1'b1, m_b_};
    assign ov_  = m_t_[20]; 

    CLZ #(.WIDTH(41)) Ze(.in(m_t_), .out(zeros_));

endmodule


// Modulo CLZ asistido por IA
module CLZ #(
    // Parameters
        parameter WIDTH = 64,
        parameter LOG   = $clog2(WIDTH)
    )(
    // Inputs
        input  logic [WIDTH-1:0] in,
        
    // Outputs
        output logic [LOG:0] out   // +1 para representar WIDTH
    );

    generate
        if (WIDTH == 1) begin : base_case
            assign out = (in == 1'b0) ? 1 : 0;
        end

        else begin : recursive_case
            localparam HALF = WIDTH / 2;

            logic [LOG-1:0] clz_high;
            logic [LOG-1:0] clz_low;

            logic high_zero;

            assign high_zero = (in[WIDTH-1:HALF] == 0);

            CLZ #(.WIDTH(HALF)) clz_hi (
                .in(in[WIDTH-1:HALF]),
                .out(clz_high)
            );

            CLZ #(.WIDTH(HALF)) clz_lo (
                .in(in[HALF-1:0]),
                .out(clz_low)
            );

            always_comb begin
                if (high_zero)
                    out = HALF + clz_low;
                else
                    out = clz_high;
            end
        end
    endgenerate
endmodule