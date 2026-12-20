// Each flat vector holds {port1, port0}. See README for the interface contract.
module axi_crossbar (
    input wire clk, rst_n,
    input  wire [7:0] s_awid,
    input  wire [63:0] s_awaddr,
    input  wire [15:0] s_awlen,
    input  wire [5:0] s_awsize,
    input  wire [3:0] s_awburst,
    input  wire [5:0] s_awprot,
    input  wire [1:0] s_awvalid,
    output wire [1:0] s_awready,
    input  wire [63:0] s_wdata,
    input  wire [7:0] s_wstrb,
    input  wire [1:0] s_wlast,
    input  wire [1:0] s_wvalid,
    output wire [1:0] s_wready,
    output wire [7:0] s_bid,
    output wire [3:0] s_bresp,
    output wire [1:0] s_bvalid,
    input  wire [1:0] s_bready,
    input  wire [7:0] s_arid,
    input  wire [63:0] s_araddr,
    input  wire [15:0] s_arlen,
    input  wire [5:0] s_arsize,
    input  wire [3:0] s_arburst,
    input  wire [5:0] s_arprot,
    input  wire [1:0] s_arvalid,
    output wire [1:0] s_arready,
    output wire [7:0] s_rid,
    output wire [3:0] s_rresp,
    output wire [1:0] s_rlast,
    output wire [63:0] s_rdata,
    output wire [1:0] s_rvalid,
    input  wire [1:0] s_rready,
    output wire [7:0] m_awid,
    output wire [63:0] m_awaddr,
    output wire [15:0] m_awlen,
    output wire [5:0] m_awsize,
    output wire [3:0] m_awburst,
    output wire [5:0] m_awprot,
    output wire [1:0] m_awvalid,
    input  wire [1:0] m_awready,
    output wire [63:0] m_wdata,
    output wire [7:0] m_wstrb,
    output wire [1:0] m_wlast,
    output wire [1:0] m_wvalid,
    input  wire [1:0] m_wready,
    input  wire [7:0] m_bid,
    input  wire [3:0] m_bresp,
    input  wire [1:0] m_bvalid,
    output wire [1:0] m_bready,
    output wire [7:0] m_arid,
    output wire [63:0] m_araddr,
    output wire [15:0] m_arlen,
    output wire [5:0] m_arsize,
    output wire [3:0] m_arburst,
    output wire [5:0] m_arprot,
    output wire [1:0] m_arvalid,
    input  wire [1:0] m_arready,
    input  wire [7:0] m_rid,
    input  wire [3:0] m_rresp,
    input  wire [1:0] m_rlast,
    input  wire [63:0] m_rdata,
    input  wire [1:0] m_rvalid,
    output wire [1:0] m_rready
);
    wire [103:0] aw_in, ar_in, aw_out, ar_out;
    wire [73:0] w_in, w_out, unused_w;
    wire [77:0] b_in, b_out, r_in, r_out;
    for (genvar i=0; i<2; i=i+1) begin : pack_channels
        assign aw_in[i*52+:52] = {s_awid[i*4+:4], s_awprot[i*3+:3], s_awburst[i*2+:2], s_awsize[i*3+:3], s_awlen[i*8+:8], s_awaddr[i*32+:32]};
        assign {m_awid[i*4+:4], m_awprot[i*3+:3], m_awburst[i*2+:2], m_awsize[i*3+:3], m_awlen[i*8+:8], m_awaddr[i*32+:32]} = aw_out[i*52+:52];
        assign ar_in[i*52+:52] = {s_arid[i*4+:4], s_arprot[i*3+:3], s_arburst[i*2+:2], s_arsize[i*3+:3], s_arlen[i*8+:8], s_araddr[i*32+:32]};
        assign {m_arid[i*4+:4], m_arprot[i*3+:3], m_arburst[i*2+:2], m_arsize[i*3+:3], m_arlen[i*8+:8], m_araddr[i*32+:32]} = ar_out[i*52+:52];
        assign w_in[i*37+:37] = {s_wdata[i*32+:32], s_wstrb[i*4+:4], s_wlast[i*1+:1]};
        assign {m_wdata[i*32+:32], m_wstrb[i*4+:4], m_wlast[i*1+:1]} = w_out[i*37+:37];
        assign b_in[i*39+:39] = {{m_bid[i*4+:4], m_bresp[i*2+:2]}, 1'b1, 32'b0};
        assign {s_bid[i*4+:4], s_bresp[i*2+:2]} = b_out[i*39+33+:6];
        assign r_in[i*39+:39] = {m_rid[i*4+:4], m_rresp[i*2+:2], m_rlast[i*1+:1], m_rdata[i*32+:32]};
        assign {s_rid[i*4+:4], s_rresp[i*2+:2], s_rlast[i*1+:1], s_rdata[i*32+:32]} = r_out[i*39+:39];
    end

    axi_plane #(.WRITE(1)) writes (
        .clk(clk), .rst_n(rst_n),
        .sa(aw_in), .sav(s_awvalid), .sar(s_awready),
        .ma(aw_out), .mav(m_awvalid), .mar(m_awready),
        .sw(w_in), .swv(s_wvalid), .swr(s_wready),
        .mw(w_out), .mwv(m_wvalid), .mwr(m_wready),
        .mr(b_in), .mrv(m_bvalid), .mrr(m_bready),
        .sr(b_out), .srv(s_bvalid), .srr(s_bready)
    );
    axi_plane #(.WRITE(0)) reads (
        .clk(clk), .rst_n(rst_n),
        .sa(ar_in), .sav(s_arvalid), .sar(s_arready),
        .ma(ar_out), .mav(m_arvalid), .mar(m_arready),
        .sw(74'b0), .swv(2'b0), .swr(),
        .mw(unused_w), .mwv(), .mwr(2'b0),
        .mr(r_in), .mrv(m_rvalid), .mrr(m_rready),
        .sr(r_out), .srv(s_rvalid), .srr(s_rready)
    );
endmodule
