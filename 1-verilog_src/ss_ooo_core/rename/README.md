# Rename Stage

The **Rename Stage** sits between **Decode** and **Dispatch** in our 2-way superscalar out-of-order core. It translates architectural register names (`x0`–`x31`) into physical register IDs (`P0`–`P47`) so independent instructions can execute out of order without false dependencies, while keeping branch recovery fast (1-cycle SRAT restore) and physical register accounting leak-free.

---

## Why We Need Register Renaming

In a sequential ISA like RISC-V, multiple instructions often reuse the same architectural register names (e.g., `x5`). In an out-of-order core, that creates two **false (name) dependencies**:

* **WAW (Write-After-Write):** Two instructions write to `x5`. If the younger one finishes first, it would corrupt the architectural value.
* **WAR (Write-After-Read):** A younger instruction overwrites `x5` before an older instruction finishes reading the old value of `x5`.

Register renaming eliminates both by mapping every new destination write to a fresh physical register from a **48-entry physical register file** (`P0`–`P31` hold the initial architectural state at reset; `P32`–`P47` start in the free pool). Only **true data dependencies (RAW)** remain, now tracked unambiguously by physical register tags.

---

## Submodules

The rename stage is broken into three decoupled, unit-tested building blocks wired together by the top-level `rename_stage.sv`:

### 1. `free_list.sv` — Physical Register Allocator

Manages which of the 48 physical registers (`P0`–`P47`) are currently free using a 48-bit bitmap.

* **Reset state:** `P0`–`P31` allocated (mapped 1:1 to `x0`–`x31`), `P32`–`P47` free (`48'hFFFF_0000_0000`).
* **Allocation:** Scans from opposite ends of the bitmap (`first_idx` and `second_idx`) to supply up to 2 distinct physical registers per cycle (`alloc_req` modes `2'b00`, `2'b01`, `2'b10`, `2'b11`). Uses **all-or-nothing stalling** (`alloc_ready = 0` if the bundle needs 2 registers and only 1 is free).
* **Returns:** Accepts up to **4 returned registers per cycle** simultaneously—2 from the ROB commit path (`rob_preg0/1`) and 2 from the recovery buffer (`rec_preg0/1`). Returned IDs become visible on the next clock edge.

### 2. `srat.sv` — Speculative Register Alias Table

A 32×6-bit lookup table mapping each architectural register (`x0`–`x31`) to its latest speculative physical register (`P0`–`P47`).

* **Ports:** 4 combinational source reads (`rs1/rs2` for lanes `a` and `b`), 2 combinational stale-destination reads (`old_rd_preg_a/b`), and 2 synchronous write ports (`we[1:0]`).
* **Invariants:** `srat[0]` is hardwired to `P0` (`rd != 5'd0` guard). On same-cycle WAW (`rd_a == rd_b`), lane `b` (younger) wins.
* **1-Cycle Branch Checkpointing:** Includes 4 full snapshots (`ckpt[3:0][31:0]`). `ckpt_save` copies the clean, registered `srat` before current-cycle writes; `ckpt_restore` takes strict priority over normal writes and `ckpt_save` to restore the SRAT in a single cycle on a misprediction.

### 3. `recovery_buffer.sv` — Misprediction Recovery FIFO

A parameterizable (default `DEPTH = 16`) dual-push, dual-pop show-ahead circular FIFO built with extra-bit wrap-around pointers.

* **Why it exists:** Although `srat.sv` restores in 1 cycle on a misprediction, physical registers allocated to squashed wrong-path instructions are still marked busy in `free_list`. The ROB cannot dump all squashed IDs into `free_list` in one cycle because `free_list` only has 2 recovery return ports.
* **Operation:** Accepts up to 2 squashed IDs/cycle from the ROB (`push_valid`, clocked) and packs `2'b10` pushes cleanly to avoid bubbles. Automatically drains up to 2 IDs/cycle combinationally into `free_list.rec_preg0/1`.

### Top-Level Wrapper: `rename_stage.sv`

Connects the three submodules and implements the 2-way superscalar glue logic:

* **Intra-bundle RAW bypass (lane `a` → `b`):** If lane `a` writes a non-`x0` destination that lane `b` reads, forwards `new_rd_preg_a` onto `preg1_b` / `preg2_b`.
* **Intra-bundle WAW bypass:** If both lanes write the same non-`x0` destination (`rd_a == rd_b`), overrides `old_rd_preg_b` with `new_rd_preg_a` so `new_rd_preg_a` is never leaked.
* **Branch-in-lane-`b` splitting:** Because `srat.sv` always snapshots the registered pre-write state, if lane `a` is normal and lane `b` is a branch, lane `a` advances while lane `b` is held/split for the next cycle (`split_branch_b`).

---

## Verification & Unit Testing

Each leaf module is verified in isolation before top-level integration:

| Testbench | Key Scenarios Verified |
| --- | --- |
| `free_list_tb.sv` | Reset bitmap (`P32`–`P47` free), all four `alloc_req` modes, draining to 1 free register, all-or-nothing stall at 1 free, empty stalls, 4-way simultaneous return + next-cycle visibility, simultaneous 2-way alloc + 2-way return. |
| `srat_tb.sv` | Identity reset map across all 32 entries, normal 2-way writes, `x0` hardwired guard, same-cycle WAW (`lane b` wins), pre-write checkpoint save, multi-slot independence, `ckpt_restore` strict priority over simultaneous writes and saves. |
| `recovery_buffer_tb.sv` | Reset empty/not-full state, `2'b01` push/drain, `2'b10` bubble-free packing, `2'b11` dual push, simultaneous 2-way push + 2-way drain, asymmetric push-1/drain-2, wrap-around stress across `DEPTH = 16`. |

Integration testing for `rename_stage.sv` (`rename_stage_tb.sv`) lives in the integration test suite and verifies the full handshake across all three submodules, RAW/WAW bypass, branch-in-lane-`b` splitting, and stall propagation.

---

## Interactions with the Rest of the Core

* **From Decode (Upstream):** Receives `valid_a/b`, architectural register indices (`rs1/rs2/rd`), and minimal instruction metadata (`has_rd_a/b`, `is_branch_a/b`). Sends back `rename_stall` and `split_branch_b`.
* **To Dispatch / Issue / ROB (Downstream):** Outputs `out_valid_a/b`, bypassed source tags (`preg1/2`), newly allocated destination tags (`new_rd_preg`), stale destination tags (`old_rd_preg`, stored in the ROB for commit-time freeing), and `out_ckpt_id` for branches. Honors `downstream_stall`.
* **From ROB (Commit & Squash):** Committed instructions return their `old_rd_preg` straight to `free_list`. Mispredicted wrong-path instructions push their `new_rd_preg` into `recovery_buffer`.
* **From Execute (Branch Resolution):** On a misprediction, asserts `ckpt_restore` with the branch's saved `ckpt_restore_id` to snap `srat` back in 1 cycle.