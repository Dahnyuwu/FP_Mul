`timescale 1ns/1ns

module tb_fp_mul;

  parameter string VECTOR_FILE = "f16_mul_vectors.txt";

  logic clk;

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
        $display("\tvalue = 0x%04h\t\t|\tvalue = 0x%04h",
                 srca, srcb);

        $display("\tsign = %1d\t\t|\tsign = %1d",
                 srca[15], srcb[15]);

        $display("\texp = 0x%02h (%2d)\t\t|\texp = 0x%02h (%2d)",
                 srca[14:10], srca[14:10],
                 srcb[14:10], srcb[14:10]);

        $display("\tman = 0x%03h\t\t|\tman = 0x%03h",
                 srca[9:0],
                 srcb[9:0]);

        $display("");

        $display("RESULTS");
        $display("\tEXPECTED\t\t|\tOBTAINED");

        $display("\tvalue = 0x%04h\t\t|\tvalue = 0x%04h",
                 exp_result,
                 result);

        $display("\tsign  = %1d\t\t|\tsign  = %1d",
                 exp_result[15],
                 result[15]);

        $display("\texp = 0x%02h (%2d)\t\t|\texp = 0x%02h (%2d)",
                 exp_result[14:10],
                 exp_result[14:10],
                 result[14:10],
                 result[14:10]);

        $display("\tman = 0x%03h\t\t|\tman = 0x%03h",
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