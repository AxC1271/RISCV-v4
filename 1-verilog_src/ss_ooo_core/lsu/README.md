# Load/Store Unit (`lsu/`)

The **Load/Store Unit (LSU)** executes RV32I memory operations (`LB`, `LH`, `LW`, `LBU`, `LHU`, `SB`, `SH`, `SW`) in an out-of-order core while preserving sequential memory semantics. It buffers speculative stores until commit, tracks in-flight loads, and handles load-to-store forwarding.

---

## Why This Stage Exists

Unlike registers, memory cannot simply be renamed with a 48-entry free list. In an out-of-order core:

* **Speculative stores** must never write to data memory before retiring in order from the ROB, otherwise a mispredicted branch would permanently corrupt memory.
* **Loads** executing out of order must see values written by older, un-retired stores to the same address via **store-to-load forwarding** instead of reading stale data from memory.

---

## Submodules

| Module | File | Description |
| --- | --- | --- |
| Store Buffer | `store_buffer.sv` | Circular FIFO holding speculative stores (address, data, width/`funct3`, ROB index) until the ROB signals retirement, at which point they drain safely to data memory. Squashed on misprediction. |
| Load Queue | `load_queue.sv` | Tracks in-flight loads (address, destination `preg`, width, ROB index), checks older entries in `store_buffer.sv` for address matches (store-to-load forwarding), and issues reads to data memory when no conflict exists. |
| LSU Wrapper | `lsu_stage.sv` | Coordinates address generation (using `prf` + immediate), data memory/AXI4-Lite handshakes, forwarding muxes, misprediction squash, and CDB writeback for completed loads. |

---

## Verification & Testing

* **Unit testing (`2-sim/unit/ss_ooo_core/lsu/`):**
  * `store_buffer_tb.sv` — Allocation, full/empty backpressure, in-order commit drain to memory, and squashing uncommitted speculative stores on misprediction.
  * `load_queue_tb.sv` — Memory read dispatch, exact-address store-to-load forwarding, and byte/halfword/word sign-extension (`LB`/`LH`/`LW`/`LBU`/`LHU`).
* **Integration testing (`2-sim/integration/`):**
  * Wire `lsu_stage` with `commit_stage` (ROB) and a data memory model to verify speculative stores never commit after a squash and back-to-back store → load sequences always observe the newest data.

---

## Interface with the Rest of the Core

* **From Dispatch (`dispatch/`):** Allocates entries for loads and stores along with their ROB index and destination `preg` (for loads). Returns `lsu_ready` for backpressure.
* **From Commit (`commit/`):** Receives store-commit strobes to drain retired entries from `store_buffer.sv` to memory, and squash signals to discard wrong-path stores/loads.
* **To Issue & Commit (CDB):** Broadcasts completed load data (`cdb_valid`, `cdb_preg`, `cdb_rob_idx`, `cdb_data`).
* **To Data Memory / AXI4-Lite (`memory/`, `axi4-lite_proto/`):** Issues aligned data reads (loads) and committed writes (stores).