// One hexadecimal stimulus word and one pre-edge observation per clock.
module bridge;
    reg clk=0, rst_n=0;
    reg  [7:0] s_awid;
    reg  [63:0] s_awaddr;
    reg  [15:0] s_awlen;
    reg  [5:0] s_awsize;
    reg  [3:0] s_awburst;
    reg  [5:0] s_awprot;
    reg  [1:0] s_awvalid;
    reg  [63:0] s_wdata;
    reg  [7:0] s_wstrb;
    reg  [1:0] s_wlast;
    reg  [1:0] s_wvalid;
    reg  [1:0] s_bready;
    reg  [7:0] s_arid;
    reg  [63:0] s_araddr;
    reg  [15:0] s_arlen;
    reg  [5:0] s_arsize;
    reg  [3:0] s_arburst;
    reg  [5:0] s_arprot;
    reg  [1:0] s_arvalid;
    reg  [1:0] s_rready;
    reg  [1:0] m_awready;
    reg  [1:0] m_wready;
    reg  [7:0] m_bid;
    reg  [3:0] m_bresp;
    reg  [1:0] m_bvalid;
    reg  [1:0] m_arready;
    reg  [7:0] m_rid;
    reg  [3:0] m_rresp;
    reg  [1:0] m_rlast;
    reg  [63:0] m_rdata;
    reg  [1:0] m_rvalid;
    wire [1:0] s_awready;
    wire [1:0] s_wready;
    wire [7:0] s_bid;
    wire [3:0] s_bresp;
    wire [1:0] s_bvalid;
    wire [1:0] s_arready;
    wire [7:0] s_rid;
    wire [3:0] s_rresp;
    wire [1:0] s_rlast;
    wire [63:0] s_rdata;
    wire [1:0] s_rvalid;
    wire [7:0] m_awid;
    wire [63:0] m_awaddr;
    wire [15:0] m_awlen;
    wire [5:0] m_awsize;
    wire [3:0] m_awburst;
    wire [5:0] m_awprot;
    wire [1:0] m_awvalid;
    wire [63:0] m_wdata;
    wire [7:0] m_wstrb;
    wire [1:0] m_wlast;
    wire [1:0] m_wvalid;
    wire [1:0] m_bready;
    wire [7:0] m_arid;
    wire [63:0] m_araddr;
    wire [15:0] m_arlen;
    wire [5:0] m_arsize;
    wire [3:0] m_arburst;
    wire [5:0] m_arprot;
    wire [1:0] m_arvalid;
    wire [1:0] m_rready;
    axi_crossbar dut(.*);
    reg [391:0] stimulus;
    initial begin
        if ($test$plusargs("trace")) begin
            $dumpfile("build/crossbar.vcd");
            $dumpvars(0,dut);
        end
        #5 clk=1;
        #5 clk=0;
        rst_n=1;
        while ($fscanf(32'h80000000,"%h",stimulus)==1) begin
            {s_awid,s_awaddr,s_awlen,s_awsize,s_awburst,s_awprot,s_awvalid,s_wdata,s_wstrb,s_wlast,s_wvalid,s_bready,s_arid,s_araddr,s_arlen,s_arsize,s_arburst,s_arprot,s_arvalid,s_rready,m_awready,m_wready,m_bid,m_bresp,m_bvalid,m_arready,m_rid,m_rresp,m_rlast,m_rdata,m_rvalid}=stimulus;
            #4;
            $display("@%b",{s_awready,s_wready,s_bid,s_bresp,s_bvalid,s_arready,s_rid,s_rresp,s_rlast,s_rdata,s_rvalid,m_awid,m_awaddr,m_awlen,m_awsize,m_awburst,m_awprot,m_awvalid,m_wdata,m_wstrb,m_wlast,m_wvalid,m_bready,m_arid,m_araddr,m_arlen,m_arsize,m_arburst,m_arprot,m_arvalid,m_rready});
            $fflush();
            #1 clk=1;
            #5 clk=0;
        end
        $finish;
    end
endmodule
