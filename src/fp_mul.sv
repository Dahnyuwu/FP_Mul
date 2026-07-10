module fp_mul(
// Inputs
    input  logic [15:0] srca,
    input  logic [15:0] srcb,
    input  logic [2:0]  rm,      // modo de redondeo   RNE=0, RTZ=1, RDN=2, RUP=3, RMM=4

// Outputs
    output logic [15:0] result,
    output logic [4:0]  fflags   // {NV, DZ, OF, UF, NX}
);

    logic           ov_, d_a_, d_b_;
    logic   [5:0]   zeros_, nz_;
    logic   [3:0]   zeros_a_, zeros_b_, e_a_d_, e_b_d_;
    logic   signed [7:0]   e_t_;
    logic           s_a_, s_b_;
    logic   [4:0]   e_a_, e_b_;
    logic   [10:0]  m_a_, m_b_, m_a_d_, m_b_d_;
    logic   [21:0]  m_r_, m_l_, m_t_;

    assign fflags = 5'b0;
    

    // Reorder FP 
        assign s_a_     = srca[15];
        assign e_a_     = (~|srca[14:10]) ? 5'b1: srca[14:10];
        assign m_a_     = {|srca[14:10], srca[9:0]};
        assign m_a_d_   = m_a_ << (zeros_a_ - 5);  
        assign d_a_     = |srca[14:10];

        assign s_b_     = srcb[15];
        assign e_b_     = (~|srcb[14:10]) ? 5'b1: srcb[14:10];
        assign m_b_     = {|srcb[14:10], srcb[9:0]};  // 0 for dernomal, 1 for normal
        assign m_b_d_   = m_b_ << (zeros_b_ - 5);  
        assign d_b_     = |srcb[14:10];                // Denormal B

    // Result sign
        assign result[15] = s_a_ ^ s_b_;

    // Ajuste de exponente
        assign nz_  = ov_ ? 5'h01: ~(zeros_ - 11) + 1;
    
    // Calculo Denormal Exp a & b
        assign e_a_d_ = ~d_a_ ? zeros_a_: 4'b0;
        assign e_b_d_ = ~d_b_ ? zeros_b_: 4'b0;

    // Calculo de exponente
        assign e_t_ = ($signed(e_a_ + e_b_ - 15 + zeros_ - 11) < $signed(-14)) ? 8'b0: $signed(e_a_ + e_b_ - 15 + zeros_ - 11);

    assign result[14:10] = (e_t_ > 'h1E) ? 5'h1F: (e_t_[4:0]);

    assign result[9:0] = (e_t_ > 'h1E) ? 10'b0: (m_t_[21] ? m_r_[19:10]: m_l_[19:10]); 
    
    assign m_r_ = m_t_ >> 1;
    assign m_l_ = m_t_ << (zeros_ - 11);

    // Primer approach de mantisa
        assign m_t_ =   (~d_a_ & ~d_b_) ? ((m_a_d_) * (m_b_d_)):
                        (~d_a_)         ? ((m_a_d_) * m_b_):
                        (~d_b_)         ? (m_a_ * (m_b_d_)):
                                          (m_a_ * m_b_);
        // Deteccion de overflow
        assign ov_  = m_t_[21];
    
    // Normalizacion result
        CLZ #(.WIDTH(21+11)) Ze (.in({11'b0, m_t_[20:0]}), .out(zeros_));

    // Denormal A shifts
        CLZ #(.WIDTH(11+5)) Zea(.in(m_a_), .out(zeros_a_));
    
    // Denormal B shifts
        CLZ #(.WIDTH(11+5)) Zeb(.in(m_b_), .out(zeros_b_));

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