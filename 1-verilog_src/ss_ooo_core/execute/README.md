# Execute Stage (`execute/`)

The **Execute Stage** houses the Physical Register File (PRF) and the functional units that perform RV32I arithmetic, logic, and branch evaluation. It resolves branches (triggering 1-cycle SRAT recovery and fetch redirects on mispredictions) and broadcasts completed results on the Common Data Bus (CDB).

---

## Why This Stage Exists

Decoupling execution from program order lets independent instructions run across two parallel ALU lanes immediately after `issue/` selects them. Keeping the PRF here avoids duplicating large register arrays in earlier pipeline stages since operands are only read right before execution.

---

## Submodules

| Module | File | Description |
| --- | --- | --- |
| Physical Register File | `prf.sv` | 48- or 64-entry register file indexed by physical register ID (`P0`–`P47`). Provides read ports for up to 2 issued instructions (4 source reads) and write ports for completed results (`P0` hardwired to `32'd0`). |
| ALU | `alu.sv` | Combinational RV32I arithmetic/logic unit (`ADD`, `SUB`, `AND`, `OR`, `XOR`, `SLL`, `SRL`, `SRA`, `SLT`, `SLTU`). Instantiated twice for 2-way parallel execution. |
| Branch Unit | `branch_unit.sv` | Evaluates conditional branches (`BEQ`, `BNE`, `BLT`, `BGE`, `BLTU`, `BGEU`) and `JAL`/`JALR` targets. Detects mispredictions, asserts `ckpt_restore` + `ckpt_restore_id`, drives fetch redirect, and emits predictor update signals (`pred_update_*`). |
| Execute Wrapper | `execute_stage.sv` | Connects `prf.sv`, dual `alu.sv` instances, and `branch_unit.sv`, driving the 2-wide CDB writeback broadcast back to `issue/` and `commit/`. |

---

## Verification & Testing

* **Unit testing (`2-sim/unit/ss_ooo_core/execute/`):**
  * `prf_tb.sv` — Concurrent multi-port reads/writes, `P0` hardwired to zero, and same-cycle write-to-read bypass behavior (if enabled).
  * `alu_tb.sv` — Directed and corner-case tests for every RV32I ALU op (signed vs. unsigned comparisons, shift edge cases, overflow).
  * `branch_unit_tb.sv` — Tests all branch conditions, target calculation, mispredict detection, and recovery/redirect pulse generation.
* **Integration testing (`2-sim/integration/`):**
  * Verify `issue_stage` → `execute_stage` → CDB wakeup feedback loop and `branch_unit` → `rename_stage` checkpoint restore.

---

## Interface with the Rest of the Core

* **From Issue (`issue/`):** Receives up to 2 issued instructions per cycle with physical source/destination tags, immediates, and control signals.
* **To Issue & Commit (CDB):** Broadcasts `cdb_valid`, `cdb_preg`, `cdb_rob_idx`, and `cdb_data` to wake waiting instructions and mark ROB entries complete.
* **To Rename (`rename/`):** Drives `ckpt_restore` and `ckpt_restore_id` on branch mispredictions.
* **To Fetch (`fetch/`):** Drives misprediction redirect (`redirect_valid`, `redirect_pc`) and branch predictor training updates (`bp_update_*`).