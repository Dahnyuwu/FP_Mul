module fp_mul(
// Inputs
    input  logic [15:0] srca,
    input  logic [15:0] srcb,
    input  logic [2:0]  rm,      // modo de redondeo   RNE=0, RTZ=1, RDN=2, RUP=3, RMRM=4
    input  logic clk, rst,

// Outputs
    output logic [15:0] result,
    output logic [4:0]  fflags   // {NV, DZ, OF, UF, NX}
);

    logic [15:0] srcaR, srcbR, resultR;
    logic [2:0] rmR;
    logic [4:0] fflagsR;


    Register #(.LENGTH(16)) srca_reg(.clk(clk), .rst(rst), .ena(1'b1), .in(srca), .out(srcaR));
    Register #(.LENGTH(16)) srcb_reg(.clk(clk), .rst(rst), .ena(1'b1), .in(srcb), .out(srcbR));
    Register #(.LENGTH(3)) rm_reg(.clk(clk), .rst(rst), .ena(1'b1), .in(rm), .out(rmR));

    Register #(.LENGTH(16)) result_reg(.clk(clk), .rst(rst), .ena(1'b1), .in(result), .out(resultR));
    Register #(.LENGTH(5)) fflags_reg(.clk(clk), .rst(rst), .ena(1'b1), .in(fflags), .out(fflagsR));

    logic           ov_, d_a_, d_b_;
    logic   [5:0]   zeros_, nz_;
    logic   [3:0]   zeros_a_, zeros_b_, e_a_d_, e_b_d_;
    logic   signed [11:0]   e_t_, e_t_d_, e_adj_;
    logic           s_a_, s_b_;
    logic   [4:0]   e_a_, e_b_;
    logic   [10:0]  m_a_, m_b_, m_a_d_, m_b_d_;
    logic   [10:0]   m_f_1_, m_f_2_;
    logic   [21:0]  m_r_, m_l_, m_t_, m_d_;
    logic           g_, r_, s_, l_, r_up_;
    logic           NaNa_, NaNb_, sNaN_a_, sNaN_b_, zero_a_, zero_b_, inf_a_, inf_b_;
    logic           NV_, DZ_, OF_, UF_, NX_;

    localparam RNE = 3'd0;
    localparam RTZ = 3'd1;
    localparam RDN = 3'd2;
    localparam RUP = 3'd3;
    localparam RMRM = 3'd4;

    // Reorder FP 
        // Valores A
            assign s_a_     = srcaR[15];                                 // Signo
            assign e_a_     = (~|srcaR[14:10]) ? 5'b1: srcaR[14:10];      // Exponente A con manejo de dernormRal 1 para Exp = 0
            assign m_a_     = {|srcaR[14:10], srcaR[9:0]};                // Mantisa A con extension de bit implicito y manejo denormRal
            assign m_a_d_   = m_a_ << (zeros_a_ - 5);                   // Mantisa denormRal normRalizada (-5 por bug de CLZ)
            assign d_a_     = |srcaR[14:10];                             // Indicador de valor denormRal

        // Valores B
            assign s_b_     = srcbR[15];                                 // Signo
            assign e_b_     = (~|srcbR[14:10]) ? 5'b1: srcbR[14:10];      // Exponente B con manejo de dernormRal 1 para Exp = 0
            assign m_b_     = {|srcbR[14:10], srcbR[9:0]};                // Mantisa B con extension de bit implicito y manejo denormRal       
            assign m_b_d_   = m_b_ << (zeros_b_ - 5);                   // Mantisa denormRal normRalizada (-5 por bug de CLZ)
            assign d_b_     = |srcbR[14:10];                             // Indicador de valor denormRal    

    // Calculo DenormRal Exp a & b
        assign e_a_d_ = ~d_a_ ? (zeros_a_ - 5): 4'b0;                   // Shifts denormRal (-5 por bug de CLZ)
        assign e_b_d_ = ~d_b_ ? (zeros_b_ - 5): 4'b0;                   // Shifts denormRal (-5 por bug de CLZ)
        assign e_t_d_ = -e_t_ - 14;                                     // Shift para denormRalizar

    // Casos especiales
        assign NaNa_ = &e_a_;                                           // Calculo de NaN
        assign NaNb_ = &e_b_;                                           // Calculo de NaN
        assign sNaN_a_ = NaNa_ & ~m_a_[9];                              // Calculo de qNaN   
        assign sNaN_b_ = NaNb_ & ~m_b_[9];                              // Calculo de qNaN           
        assign zero_a_ = ~( |srcaR[14:0] );                              // Zero A
        assign zero_b_ = ~( |srcbR[14:0] );                              // Zero B
        assign inf_a_  = (&srcaR[14:10]) & ~( |srcaR[9:0] );              // Inf A
        assign inf_b_  = (&srcbR[14:10]) & ~( |srcbR[9:0] );              // Inf B

    // Calculo de exponente
        assign e_t_ = (e_a_ - 15 - e_a_d_) + (e_b_ - 15 - e_b_d_);      // Calculo de exp temporal
        assign  e_adj_ = e_t_ + m_t_[21] + m_f_2_[10];

    // Mantisas intermRedias
        assign m_f_1_   =    (e_t_ > 30)   ? 10'b0:
                            (e_t_ < -14)  ? m_d_[19:10]:
                            (m_t_[21])    ? m_r_[19:10]: 
                                            m_l_[19:10]; 

        assign m_f_2_   = m_f_1_ + r_up_;
        
        assign m_d_ = m_t_ >> e_t_d_;                                       // Mantisa denormRal
        assign m_r_ = m_t_ >> 1;                                            // Mantisa overflow
        assign m_l_ = m_t_ << (zeros_ - 11);                                // Mantisa normRalizada (-11 por bug CLZ)

        assign m_t_ =   (~d_a_ & ~d_b_) ? ((m_a_d_) * (m_b_d_)) :           // Mantisa con denormRal
                        (~d_a_)         ? ((m_a_d_) * m_b_)     :           // Mantisa con denormRals
                        (~d_b_)         ? (m_a_ * (m_b_d_))     :           // Mantisa con denormRals
                                          (m_a_ * m_b_);                    // Mantisa sin denormRals
    
    // Signo final
        assign result[15] = (NaNa_) ? s_a_:                                     // Asignacion del NaN
                            (NaNb_) ? s_b_:                                     // Asignacion del NaN
                                      s_a_ ^ s_b_;                              // Calculo de signo

    // Exponente final
        assign result[14:10] =  (NaNa_) ? srcaR[14:10] :
                                (NaNb_) ? srcbR[14:10] :
                                (e_adj_ > 15)  ? 5'h1F :
                                (e_adj_ < -14) ? 5'h00 :
                                                (e_adj_ + 15);

    // Mantisa final
        assign result[9:0] =    (NaNa_) ? m_a_[9:0]:                             // Asignacion del NaN
                                (NaNb_) ? m_b_[9:0]:                             // Asignacion del NaN
                                (result[14:10] == 'h1F) ? 10'b0: 
                                (m_f_2_[10]) ? m_f_2_[10:1]: 
                                            m_f_2_[9:0]; 

    // Banderas
        assign NV_ = (inf_a_ & zero_b_) | (inf_b_ & zero_a_) | sNaN_a_ | sNaN_b_;
        assign DZ_ = 1'b0;
        assign OF_ = ~(NaNa_ | NaNb_) & (e_adj_ > 15);
        assign NX_ = ~(NaNa_ | NaNb_) & (g_ | r_ | s_);
        assign UF_ = ~(NaNa_ | NaNb_) & (e_adj_ < -14) & NX_;

        assign fflags = {NV_, DZ_, OF_, UF_, NX_};

    // Bits redondeo 
        assign l_ = m_f_1_[10];                                           // LSB
        assign g_ = m_f_1_[9];                                            // Guard
        assign r_ = m_f_1_[8];                                            // Round
        assign s_ = |m_f_1_[7:0];                                         // Sticky

        assign r_up_ =  (rmR == RNE) ? (g_ & (r_ | s_ | l_)) :
                        (rmR == RTZ) ? 1'b0 :
                        (rmR == RDN) ? ((s_a_ ^ s_b_)  & (g_ | r_ | s_)) :
                        (rmR == RUP) ? (~(s_a_ ^ s_b_) & (g_ | r_ | s_)) :
                        (rmR == RMRM) ? g_ :
                                      1'b0;
    
    // Shifts normRalizacion, denormRal A y denormRal B
        CLZ #(.WIDTH(21+11)) Ze (.in({11'b0, m_t_[20:0]}), .out(zeros_));
        CLZ #(.WIDTH(11+5)) Zea(.in(m_a_), .out(zeros_a_));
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