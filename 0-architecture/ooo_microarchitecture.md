# NOVA 2-Way Superscalar OoO Core — Microarchitecture Specification

This document captures the finalized microarchitectural decisions, invariants, and interface contracts for the **NOVA** 2-way superscalar Out-of-Order (OoO) RV32I core (`1-verilog_src/ss_ooo_core/`).

---

## 1. High-Level Parameters

| Parameter | Value | Notes |
| --- | --- | --- |
| **ISA** | RV32I | Dual-issue (2-way superscalar) |
| **Dispatch / Retire Width** | 2 instructions/cycle | Lane A (older), Lane B (younger) |
| **Register File Architecture** | Merged Physical Register File (PRF) | No separate Architectural Register File (ARF) |
| **Physical Registers (`PRF`)** | 48 entries (6-bit `preg` IDs) | `p0`–`p47`; `p0` hardwired to `x0` (zero) |
| **Branch Checkpoints** | 4 checkpoints | Managed inside `srat.sv` |
| **Reorder Buffer (`ROB`)** | 16 entries (4-bit `rob_idx`) | Circular ring buffer with Option A walk-back squash |

---

## 2. Register Renaming & Merged PRF Model

NOVA uses a **merged PRF** architecture rather than a separate ARF + ROB-data design (such as classic Tomasulo / Intel P6).

* **Data Storage (`PRF`):** Both speculative and committed register values reside in the same Physical Register File. Results are written directly to `PRF[new_rd_preg]` upon execution completion.
* **Speculative Mapping (`srat.sv`):** Maps architectural registers (`x0`–`x31`) to their latest in-flight physical register (`preg`). Supports 4 checkpoints for branch misprediction rollback.
* **Committed Mapping (`crat.sv`):** Maps architectural registers (`x0`–`x31`) to their latest retired physical register. Architectural state at any point is defined as `PRF[crat[reg]]`.
* **`x0` Protection:** Both `srat.sv` and `crat.sv` enforce `rd != 5'd0` guards locally so `x0` always maps to `p0`.

### Physical Register Recycling Invariants

To prevent a live physical register from ever being overwritten by a younger instruction:

1. **`free_list.sv`** only allocates unused physical registers (`new_rd_preg`).
2. **Normal Commit:** `old_rd_preg` is returned to `free_list` only when the instruction that replaced it retires in order at `rob[head]`.
3. **Mispredict Squash:** `new_rd_preg` is returned to `free_list` via `recovery_buffer.sv` when its wrong-path instruction is squashed out of the ROB.
4. **Trap / Exception Recovery (Planned):** On a precise exception at `rob[head]`, `crat` updates are suppressed and `srat` is restored from `crat_out`.

---

## 3. Commit Stage & `crat.sv` (`1-verilog_src/ss_ooo_core/commit/`)

### `crat.sv`

* **Reset State:** Identity mapping (`crat[i] <= i[5:0]` for `i = 0..31`).
* **Write Ordering:** `we[0]` corresponds to **Lane A (older)** and `we[1]` corresponds to **Lane B (younger)**. Because non-blocking assignments evaluate in order, Lane B naturally wins on an intra-bundle WAW (`rd_a == rd_b`).
* **Guard:** Writes are gated with `rd_a != 5'd0` / `rd_b != 5'd0`.
* **Trap Output:** Exposes `crat_out` to restore `srat` during exception/interrupt handling. *(For broad simulator compatibility such as `iverilog -g2012`, prefer a packed port `output logic [31:0][5:0] crat_out` assigned in a loop.)*

---

## 4. Reorder Buffer — `rob.sv`

The ROB is a **16-entry circular ring buffer** (`entries[15:0]`), holding **one instruction per slot**. Lane A accesses `head`/`tail`; Lane B accesses `head + 1`/`tail + 1` with natural 4-bit wrap-around.

### Entry Struct (`rob_entry_t`)

```systemverilog
typedef struct packed {
    logic       valid;       // Slot holds an in-flight instruction
    logic       done;        // Execution finished (set via CDB/LSU writeback)
    logic       has_rd;      // Writes an architectural destination register
    logic [4:0] rd;          // Architectural destination register ID
    logic [5:0] new_rd_preg; // Newly allocated PRF index (to crat or recovery_buffer)
    logic [5:0] old_rd_preg; // Previous PRF index (to free_list on normal commit)
    logic       is_store;    // Store instruction (commits in order at head)
    logic       is_branch;   // Branch instruction
    logic       exception;   // Fault flag (deferred until instruction reaches head)
    logic [3:0] exc_code;    // RISC-V cause code (valid only when exception == 1)
} rob_entry_t;
```

*(Note: 32-bit instruction results are **not** stored in the ROB; they live in the PRF.)*

### Pointer & Occupancy Rules

* `head [3:0]`: Oldest in-flight instruction (retire Lane A).
* `tail [3:0]`: Next free slot (dispatch Lane A).
* `count [4:0]`: Exact occupancy (`0..16`).
* **Single-delta updates:** Always compute `alloc_cnt`, `retire_cnt`, and `squash_cnt` combinationally before updating `tail`, `head`, and `count` with a single non-blocking assignment (`<=`) per flop per clock edge.
  * In `NORMAL` state: `count <= count + alloc_cnt - retire_cnt;`
* **Space Status (combinational off `count`):**
  * `rob_full`: high when `count >= 5'd15` or `curr_state == SQUASHING` (cannot accept a 2-instruction bundle).
  * `can_alloc_1`: high when `count <= 5'd15` and `curr_state == NORMAL` (allows a 1-instruction bundle into the 16th slot).

### Option A Walk-Back Squash FSM

Two-state FSM (`NORMAL`, `SQUASHING`):

* **`NORMAL`:**
  * Accepts 0–2 allocations at `tail` / `tail + 1`.
  * Accepts 0–2 writebacks marking `done <= 1` (and recording `exception`/`exc_code` if `wb_exc == 1`).
  * Retires 0–2 instructions from `head` / `head + 1`.
  * On `squash_valid`: latches `squash_target <= squash_rob_idx + 4'd1` (preserving the branch itself) and transitions to `SQUASHING`.
* **`SQUASHING`:**
  * Pauses allocation and retirement.
  * Walks `tail` backward by up to 2 entries per cycle (`tail - 1`, `tail - 2`) toward `squash_target`.
  * Clears `valid <= 0`, decrements `count`, and pushes valid destination `new_rd_preg` values (`valid && has_rd && rd != 5'd0`) to `recovery_buffer` (`rec_push_valid[1:0]`, `rec_push_preg0/1`).
  * Guards the final slot so when `(tail - 4'd1) == squash_target`, only 1 slot is walked back.
  * Transitions back to `NORMAL` once `tail` reaches `squash_target`.

### Port Interface Summary

| Group | Signals | Direction | Notes |
| --- | --- | --- | --- |
| **Clock / Reset** | `clk`, `rst_n` | In | Active-low async reset |
| **Dispatch (Alloc)** | `alloc_valid[1:0]`, `alloc_has_rd_a/b`, `alloc_rd_a/b[4:0]`, `alloc_new_rd_preg_a/b[5:0]`, `alloc_old_rd_preg_a/b[5:0]`, `alloc_is_store_a/b`, `alloc_is_branch_a/b` | In | Written at `tail` / `tail+1` on posedge |
| **Alloc Status / IDs** | `rob_full`, `can_alloc_1`, `alloc_idx_a/b[3:0]` | Out | `alloc_idx` = `tail` / `tail+1` |
| **Writeback (CDB/LSU)** | `wb_valid[1:0]`, `wb_rob_idx_a/b[3:0]`, `wb_exc_a/b`, `wb_exc_code_a/b[3:0]` | In | Sets `done <= 1`; `exc_code` gated by `wb_exc` |
| **Branch Mispredict** | `squash_valid`, `squash_rob_idx[3:0]` | In | Triggers `NORMAL -> SQUASHING` |
| **Recovery Buffer Push** | `rec_push_valid[1:0]`, `rec_push_preg0[5:0]`, `rec_push_preg1[5:0]` | Out | Sends squashed `new_rd_preg` (2/cycle) |
| **Commit Peek (Head)** | `head_valid[1:0]`, `head_done[1:0]`, `head_has_rd[1:0]`, `head_rd_a/b[4:0]`, `head_new_rd_preg_a/b[5:0]`, `head_old_rd_preg_a/b[5:0]`, `head_is_store[1:0]`, `head_exc[1:0]`, `head_exc_code_a/b[3:0]` | Out | Straight off `entries[head]` and `entries[head+1]` |
| **Commit Advance** | `retire_en[1:0]` | In | Clears `valid`, advances `head`, decrements `count` |

---

## 5. Planned / Remaining Subsystems (To Be Documented)

* `dispatch/` — Glue and backpressure between `rename/`, `commit/`, `issue/`, and `lsu/`.
* `issue/` — Issue queue, CDB wakeup, and 2-way select arbiter.
* `execute/` — 48-entry PRF, dual ALUs, branch unit, and CDB broadcast.
* `fetch/` — PC generation, instruction memory fetch, `split_branch_b` handling, BHT/BTB.
* `lsu/` — Load queue, store buffer, store-to-load forwarding, and in-order store commit.
* **Traps & Interrupts** — Wiring `head_exc`/`head_exc_code` in `commit_stage.sv` to suppress `crat` writes and trigger `trap_flush`.