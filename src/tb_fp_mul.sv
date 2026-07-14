`timescale 1ns/1ns

module tb_fp_mul;

  parameter string VECTOR_FILE = "f16_mul_vectors.txt";

  logic clk, rst;

  //--------------------------------------------------------------------------
  // Estímulos
  //--------------------------------------------------------------------------
  logic [15:0] srca;
  logic [15:0] srcb;
  logic [2:0]  rm;

  //--------------------------------------------------------------------------
  // Salidas DUT
  //--------------------------------------------------------------------------
  logic [15:0] result;
  logic [4:0]  fflags;

  //--------------------------------------------------------------------------
  // Valores esperados
  //--------------------------------------------------------------------------
  logic [15:0] exp_result;
  logic [4:0]  exp_flags;

  int num_pass;
  int num_errors;

  //--------------------------------------------------------------------------
  // DUT
  //--------------------------------------------------------------------------
  fp_mul dut (
    .clk(clk),
    .rst(rst),
    .srca   (srca),
    .srcb   (srcb),
    .rm     (rm),
    .result (result),
    .fflags (fflags)
  );

  //--------------------------------------------------------------------------
  // Clock
  //--------------------------------------------------------------------------
  initial begin
    clk = 0;
    rst=0;
    #5 rst=1;
    forever #5 clk = ~clk;
  end

  //--------------------------------------------------------------------------
  // Main
  //--------------------------------------------------------------------------
  initial begin
    int fd;
    int code;
    int idx;
    bit pass;

    int rm_i;
    int a_i;
    int b_i;
    int res_i;
    int flags_i;

    num_pass   = 0;
    num_errors = 0;
    idx        = 0;

    fd = $fopen(VECTOR_FILE, "r");

    if (fd == 0) begin
      $fatal(1,
        "No se pudo abrir el archivo de vectores: %s",
        VECTOR_FILE
      );
    end

    while (!$feof(fd)) begin

      code = $fscanf(
        fd,
        "%h %h %h %h %h",
        rm_i,
        a_i,
        b_i,
        res_i,
        flags_i
      );

      if (code != 5)
        continue;

      //----------------------------------------------------------------------
      // Aplicar estímulos
      //----------------------------------------------------------------------
      @(posedge clk);

      srca       = a_i[15:0];
      srcb       = b_i[15:0];
      rm         = rm_i[2:0];
      exp_result = res_i[15:0];
      exp_flags  = flags_i[4:0];

      //----------------------------------------------------------------------
      // Comparar
      //----------------------------------------------------------------------
      @(negedge clk);

      pass  = 1;
      pass &= (exp_result == result);
      pass &= (exp_flags  == fflags);

      if (pass) begin
        num_pass++;
      end
      else begin

        $error("Error iter %0d : rm = %0d", idx, rm);

        $display("");
        $display("==============================================================================");
        $display("Round Mode = %0d", rm);
        $display("");

        $display("OPERANDS");
        $display("SRCA\t\t\t\t|\tSRCB");
        $display("\tvalue = h'%04h\t\t|\tvalue = h'%04h",
                 srca, srcb);

        $display("\tsign  = d'%1d\t\t|\tsign  = d'%1d",
                 srca[15], srcb[15]);

        $display("\texp   = h'%02h\t\t|\texp   = h'%02h",
                 srca[14:10], srcb[14:10]);

        $display("\tman   = h'%03h\t\t|\tman   = h'%03h",
                 srca[9:0], srcb[9:0]);

        $display("");

        $display("RESULTS");
        $display("\tEXPECTED\t\t|\tOBTAINED");

        $display("\tvalue = h'%04h\t\t|\tvalue = h'%04h",
                 exp_result,
                 result);

        $display("\tsign  = d'%1d\t\t|\tsign  = d'%1d",
                 exp_result[15],
                 result[15]);

        $display("\texp   = h'%02h\t\t|\texp   = h'%02h",
                 exp_result[14:10],
                 result[14:10]);

        $display("\tman   = h'%03h\t\t|\tman   = h'%03h",
                 exp_result[9:0],
                 result[9:0]);

        $display("");

        $display("DIFF");
        $display("  sign_diff = %5d",
                 result[15] - exp_result[15]);

        $display("  exp_diff  = %5d",
                 $signed({1'b0,result[14:10]}) -
                 $signed({1'b0,exp_result[14:10]}));

        $display("  man_diff  = %5d",
                 $signed({1'b0,result[9:0]}) -
                 $signed({1'b0,exp_result[9:0]}));

        $display("");

        // $display("INTERNALS");
        // $display("  zeros_ = d'%0d", dut.zeros_ - 11);
        // $display("  e_t_   = h'%0h", dut.e_t_);
        // $display("  ov_    = d'%0d", dut.ov_);
        // $display("  m_t_   = h'%0h", dut.m_t_);
        // $display("  e_t_d_ = h'%0h", dut.e_t_d_);
        // $display("  e_a_   = h'%0h", dut.e_a_);
        // $display("  e_a_d_ = h'%0h", dut.e_a_d_);
        // $display("  e_b_   = h'%0h", dut.e_b_);
        // $display("  e_b_d_ = h'%0h", dut.e_b_d_);
        // $display("");
        $display("  Redondeo");
        $display("  m_f_1_ = h'%0h", dut.m_f_1_);
        $display("  l_ = h'%0h", dut.l_);
        $display("  g_ = h'%0h", dut.g_);
        $display("  r_ = h'%0h", dut.r_);
        $display("  s_ = h'%0h", dut.s_);
        $display("");
        // $display("  Mantisas obtenidas");
        // $display("  m_a_   = h'%0h", dut.m_a_);
        // $display("  d_a_   = h'%0h", dut.d_a_);
        // $display("  ze_a_  = d'%0d", dut.zeros_a_ - 5);
        // $display("  m_a_d_ = h'%0h", dut.m_a_d_);
        // $display("");
        // $display("  m_b_   = h'%0h", dut.m_b_);
        // $display("  d_b_   = h'%0h", dut.d_b_);
        // $display("  ze_b_  = d'%0d", dut.zeros_b_ - 5);
        // $display("  m_b_d_ = h'%0h", dut.m_b_d_);
        // $display("");

        $display("FLAGS");
        $display("  exp_flags = 0x%02h", exp_flags);
        $display("  fflags    = 0x%02h", fflags);

        $display("==============================================================================");
        $display("");

        num_errors++;

      end

      idx++;

    end

    $fclose(fd);

    $display("");
    $display("NUM_PASS   : %0d", num_pass);
    $display("NUM_ERRORS : %0d", num_errors);

    if (num_errors == 0)
      $display("TEST PASS");
    else
      $display("TEST FAILED");

    $finish();

  end

endmodule