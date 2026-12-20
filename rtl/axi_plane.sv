// Address = {ID, PROT, BURST, SIZE, LEN, ADDR}
// Return  = {ID, RESP, LAST, DATA}. B uses LAST=1 and ignores DATA.
module axi_plane #(parameter WRITE=0) (
    input wire clk, rst_n,
    input wire [103:0] sa, output wire [1:0] sar, input wire [1:0] sav,
    output wire [103:0] ma, input wire [1:0] mar, output wire [1:0] mav,
    input wire [73:0] sw, output wire [1:0] swr, input wire [1:0] swv,
    output wire [73:0] mw, input wire [1:0] mwr, output wire [1:0] mwv,
    input wire [77:0] mr, output wire [1:0] mrr, input wire [1:0] mrv,
    output wire [77:0] sr, input wire [1:0] srr, output reg [1:0] srv
);
    reg [51:0] addr [0:1];
    reg [36:0] data [0:1];
    reg [38:0] resp [0:1];
    reg [7:0] remaining [0:1];
    reg [1:0] busy, buffered, ended, error, dest;
    reg [1:0] locked, owner, turn, sent;
    wire [1:0] pop, take;
    assign sar = ~busy;
    assign swr = WRITE ? ~(buffered | ended) : 2'b00;

    // A target keeps its grant until the requester consumes the final response.
    for (genvar t=0; t<2; t=t+1) begin : target
        wire [1:0] req = busy & ~error & (t ? dest : ~dest);
        wire winner = req[1] && (!req[0] || turn[t]);
        wire src = owner[t];
        assign ma[t*52+:52] = addr[src];
        assign mav[t] = locked[t] && !sent[t];
        // W may precede the AW handshake. Never gate WVALID on AWREADY.
        assign mw[t*37+:37] = data[src];
        assign mwv[t] = WRITE && locked[t] && buffered[src];
        assign mrr[t] = locked[t] && sent[t] && (!WRITE || ended[src]) && !srv[src];
        assign pop[t] = mwv[t] && mwr[t];
        assign take[t] = mrr[t] && mrv[t];

        always @(posedge clk) begin
            if (!rst_n) begin
                locked[t] <= 0;
                sent[t] <= 0;
                owner[t] <= 0;
                turn[t] <= 0;
            end else if (!locked[t]) begin
                if (|req) begin
                    locked[t] <= 1;
                    owner[t] <= winner;
                    turn[t] <= !winner;
                    sent[t] <= 0;
                end
            end else begin
                if (mav[t] && mar[t]) sent[t] <= 1;
                if (srv[src] && srr[src] && resp[src][32]) locked[t] <= 0;
            end
        end
    end

    for (genvar i=0; i<2; i=i+1) begin : requester
        wire [51:0] a = sa[i*52+:52];
        wire [12:0] end_offset = {1'b0,a[11:0]} + {3'b0,a[39:32],2'b0} + 13'd3;
        wire invalid = |a[31:29] || |a[1:0] || a[44:43]!=2'b01 ||
                       a[42:40]!=3'd2 || end_offset[12];
        wire d = dest[i];
        wire granted = locked[d] && owner[d]==i;
        wire drain = busy[i] && error[i] && buffered[i];
        assign sr[i*39+:39] = resp[i];

        always @(posedge clk) begin
            if (!rst_n) begin
                busy[i] <= 0;
                buffered[i] <= 0;
                ended[i] <= 0;
                srv[i] <= 0;
                dest[i] <= 0;
                error[i] <= 0;
            end else begin
                if (sav[i] && sar[i]) begin
                    addr[i] <= a;
                    remaining[i] <= a[39:32];
                    dest[i] <= a[28];
                    error[i] <= invalid;
                    busy[i] <= 1;
                end
                if (swv[i] && swr[i]) begin
                    data[i] <= sw[i*37+:37];
                    buffered[i] <= 1;
                end
                if (WRITE && (drain || (granted && pop[d]))) begin
                    buffered[i] <= 0;
                    ended[i] <= data[i][0];
                end
                if (granted && take[d]) begin
                    resp[i] <= mr[d*39+:39];
                    srv[i] <= 1;
                end
                // Reject locally. Drain writes through WLAST and return every read beat.
                if (busy[i] && error[i] && !srv[i] && (!WRITE || ended[i])) begin
                    resp[i] <= {addr[i][51:48], 2'b11, (WRITE!=0 || remaining[i]==0), 32'b0};
                    srv[i] <= 1;
                end
                if (srv[i] && srr[i]) begin
                    srv[i] <= 0;
                    remaining[i] <= remaining[i] - 1'b1;
                    if (resp[i][32]) begin
                        busy[i] <= 0;
                        ended[i] <= 0;
                    end
                end
            end
        end
    end

`ifdef FORMAL
    // No target or requester progress assumptions. Check safety only.
    always @(posedge clk) if (rst_n)
        assert (!(locked==2'b11 && owner[0]==owner[1]));
    for (genvar k=0; k<2; k=k+1) begin : safety
        always @(posedge clk) if (rst_n) begin
            if (locked[k]) begin
                assert (busy[owner[k]] && !error[owner[k]]);
                assert (dest[owner[k]]==k);
            end
            if ($past(rst_n)) begin
                if ($past(mav[k] && !mar[k]))
                    assert (mav[k] && $stable(ma[k*52+:52]));
                if ($past(mwv[k] && !mwr[k]))
                    assert (mwv[k] && $stable(mw[k*37+:37]));
                if ($past(srv[k] && !srr[k]))
                    assert (srv[k] && $stable(sr[k*39+:39]));
            end
        end
    end
`endif
endmodule
