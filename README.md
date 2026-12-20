# AXI4 Crossbar Interconnect

[![Regression](https://github.com/Nitishkumar-eng/AXI4-Crossbar-Interconnect/actions/workflows/verify.yml/badge.svg)](https://github.com/Nitishkumar-eng/AXI4-Crossbar-Interconnect/actions/workflows/verify.yml)
[![MIT](https://img.shields.io/badge/license-MIT-087f70)](LICENSE)

Two initiators can access two targets concurrently. When both want the same target, a round-robin arbiter selects one burst at a time. Reads and writes arbitrate independently, so a stalled write does not reserve the read path.

[SystemVerilog](rtl/axi_crossbar.sv) · [Routing logic](rtl/axi_plane.sv) · [Scoreboard](tb/check.py) · [Regression archive](reports/results.txt)

## Architecture

```mermaid
flowchart TD
    S0["S0 · initiator"] --> A["Address capture and decode per port"]
    S1["S1 · initiator"] --> A
    A --> R["Read plane · AR and R"]
    A --> W["Write plane · AW, W and B"]
    A --> E["Local DECERR response"]
    R --> R0["Read arbiter 0"]
    R --> R1["Read arbiter 1"]
    W --> W0["Write arbiter 0"]
    W --> W1["Write arbiter 1"]
    R0 --> M0["M0"]
    W0 --> M0
    R1 --> M1["M1"]
    W1 --> M1
```

Each plane records a target's owner until the initiator accepts the final R beat or B response. This keeps return routing unambiguous even when both initiators use the same ID. The next tie favors the other initiator. Progress depends on the endpoints completing each burst.

A one-entry W buffer per initiator accepts data before the address. Once an address is decoded and granted, AWVALID and WVALID progress independently. A target can wait for W before it accepts AW. Registered return buffers hold payloads stable under backpressure.

### Interface contract

| Address range | Destination |
| --- | --- |
| 0x0000_0000 – 0x0FFF_FFFF | M0 |
| 0x1000_0000 – 0x1FFF_FFFF | M1 |
| 0x2000_0000 – 0xFFFF_FFFF | Local DECERR |

- Single clock, synchronous active-low reset. Hold reset through a rising edge before traffic. Each vector packs port 1 above port 0. Addresses retain their original value.
- AXI4 subset with 32-bit addresses and data, 4-bit IDs, 3-bit PROT, byte strobes, aligned full-width INCR bursts of 1–256 beats. No exclusive accesses, QoS, cache, region or user sidebands.
- Unmapped addresses, unaligned transfers, unsupported sizes or burst types and 4 KiB crossings return DECERR without reaching a target. Rejected reads return LEN+1 zero words. Rejected writes drain through WLAST before B.
- Endpoints must respect ID, length and LAST. There is no timeout or malformed-stream recovery.
- Each initiator and target supports one outstanding read and one outstanding write. A stalled final response blocks that target in the same direction. The single-entry buffers cannot refill on the drain edge, so each W or R path sustains at most one beat every two clocks. A two-entry elastic buffer would remove this bubble.

## Contention waveform

![Accepted transfers during two simultaneous reads and writes](reports/wave.svg)

In seed 17, both initiators request target 0 at cycle 0. The target accepts the first W beat at cycle 2 and AW at cycle 3. S0 receives B at cycle 7. S1 then uses the same target and receives B at cycle 15. The lower three rows show independent read traffic.

Each pulse is a sampled VALID and READY handshake. [Source samples](reports/events.txt) follow the rows from top to bottom. Open the full raw trace with `gtkwave build/crossbar.vcd`.

## Verification

| Seed | Cycles | Completed bursts | Initiator W + R beats | Local errors | Simultaneous target W cycles |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 17 | 3,284 | 256 | 3,022 | 77 | 123 |
| 2027 | 3,365 | 256 | 3,164 | 88 | 132 |
| 65537 | 3,442 | 256 | 3,059 | 73 | 117 |
| **Total** | **10,091** | **768** | **9,245** | **238** | **372** |

The Python driver launches two reads and two writes per batch. It predicts target order, compares all transferred fields, checks stalled payloads and injects target SLVERR responses. Directed cases include W before AW, repeated ties, identical IDs and 256-beat bursts ending exactly at a page boundary. The randomized runs are functional tests, not peak-bandwidth measurements.

[Yosys SAT](tb/formal.ys) checks both planes over ten steps including reset. Assertions cover unique ownership, correct destination, exclusion of decode errors from grants and stable output channels during stalls. These are bounded safety checks. They do not establish unbounded fairness.

Flattened Yosys 0.52 synthesis with `-noabc` reports **1,351 generic cells** including two scope metadata entries. This is a structural count. No technology library, timing or physical area is implied.

## Reproduce

On Debian 13 with Python 3, Icarus Verilog 12 and Yosys 0.52, run

```sh
apt-get update
apt-get install -y make python3 iverilog yosys=0.52-2
make check
```

Run `make sim`, `make formal` or `make synth` separately for debugging. The full check regenerates and compares the numerical summary, handshake samples and SVG. [CI](.github/workflows/verify.yml) archives the VCD and logs. The design is standalone and has not been integrated into a processor or DMA subsystem.
