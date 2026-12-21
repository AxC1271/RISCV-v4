# AXI4-Lite Interconnect & Protocol IP

Lightweight, synthesizable SystemVerilog implementation of core **AXI4-Lite** protocol infrastructure. This directory lives alongside `/ss_ooo_core` under `./1-verilog_src/` and provides the bus fabric, timing isolation, clock-domain crossing, and memory-mapped peripheral endpoints used to connect the processor to external registers and memory-mapped I/O.

---

## Directory Contents

| Module | File | Role |
| :--- | :--- | :--- |
| **Skid Buffer** | `axi_skid_buffer.sv` | Single-channel `valid`/`ready` pipeline register slice for timing closure without breaking AXI backpressure rules. |
| **CDC Bridge** | `axi_cdc_bridge.sv` | Asynchronous clock-domain crossing bridge for transferring AXI4-Lite transactions safely across independent clock domains. |
| **Crossbar** | `axi_xbar.sv` | Address-decoded interconnect routing master requests across multiple slave regions while enforcing response ordering. |
| **Slave Registers** | `axi_slave_regs.sv` | Memory-mapped control/status register (CSR) bank exposing an AXI4-Lite slave interface. |

---

## Module Summaries & Timing Contracts

### 1. `axi_skid_buffer.sv`
Breaks both forward (`valid`/payload) and backward (`ready`) combinational paths on a single AXI channel.
* **Why it matters:** Directly prevents long combinational chains across module boundaries without dropping throughput (maintains 1 transfer/cycle under full bandwidth).
* **Behavior:** Buffers one extra beat internally when downstream deasserts `ready` while upstream is still sending, keeping all outputs registered.

### 2. `axi_cdc_bridge.sv`
Safely passes AXI4-Lite channels (AW, W, B, AR, R) between asynchronous source and destination clock domains.
* **Guarantee:** Prevents metastability and ensures no request/response is dropped or duplicated across mismatched clock frequencies or phases.
* **Interface:** Each channel operates under its own local clock/reset handshake; no combinational feedthroughs cross the clock boundary.

### 3. `axi_xbar.sv`
Decodes transaction addresses to route read and write requests from upstream master(s) to downstream slave ports.
* **Key invariants:**
  * Address decoding selects a single target slave per transaction.
  * Write address (AW) and write data (W) routing stay aligned with the corresponding write response (B).
  * Unmapped addresses return a safe error response (e.g., `DECERR`) rather than hanging the bus.

### 4. `axi_slave_regs.sv`
Provides a simple, AXI4-Lite compliant register bank for memory-mapped peripherals and control/status registers.
* **Key invariants:**
  * Handles `AW`/`W` arrival ordering (simultaneous or skewed).
  * Generates clean `B` (`BRESP`) and `R` (`RRESP`) handshakes without combinational loops between `AWREADY`/`WREADY`/`BVALID` or `ARREADY`/`RVALID`.

---

## Protocol Invariants (AXI4-Lite)

All modules in this folder adhere to the standard AXI4-Lite handshake rules:
1. **No combinational `valid` → `ready` dependency loop:** A master must not wait for `READY` before asserting `VALID`.
2. **Stability under backpressure:** Once `VALID` is asserted, it and all associated payload signals must remain stable until `VALID && READY` occurs on a rising clock edge.
3. **Independent channels:** `AW`, `W`, `B`, `AR`, and `R` handshake independently; no module assumes `AW` and `W` arrive on the exact same cycle.

---

## Integration with `/ss_ooo_core`

```text
./1-verilog_src/
├── ss_ooo_core/          # 2-way superscalar OoO core (NOVA)
└── axi4-lite_protocol/   # Bus fabric, skid buffers, CDC, and MMIO slaves
    ├── axi_skid_buffer.sv
    ├── axi_cdc_bridge.sv
    ├── axi_xbar.sv
    └── axi_slave_regs.sv

```

When connecting ss_ooo_core's LSU or bus interface to external peripherals, place axi_skid_buffer slices at major block boundaries where combinational ready/valid paths need to be broken, and axi_cdc_bridge whenever the core clock differs from the peripheral clock domain.