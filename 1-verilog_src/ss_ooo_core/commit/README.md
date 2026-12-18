# Commit Stage (`commit/`)

The **Commit Stage** enforces in-order architectural retirement for instructions that execute out of order. It holds every in-flight instruction inside the Reorder Buffer (ROB) from dispatch until retirement, updates the non-speculative Committed Register Alias Table (CRAT), frees stale physical registers, and triggers recovery on branch mispredictions.

---

## Why This Stage Exists

Out-of-order execution allows younger instructions to finish before older ones, which creates two problems:

* **Precise State:** If a branch mispredicts or an instruction traps, younger wrong-path instructions must not corrupt architectural registers or memory.
* **Physical Register Reclamation:** A physical register allocated by `free_list` cannot be reused until the *next* instruction writing the same architectural register retires in program order—proving no older instruction can ever read the old value again.

The Commit stage solves both by buffering in-flight instructions in a circular FIFO ordered strictly by program order.

---

## Submodules

| Module | File | Description |
| --- | --- | --- |
| Reorder Buffer | `rob.sv` | 16-entry circular buffer supporting 2-way allocation from Dispatch, out-of-order writeback completion flags from Execute/LSU, 2-way in-order retirement, and misprediction squash. |
| Committed RAT | `crat.sv` | 32×6-bit non-speculative Register Alias Table mapping architectural registers (`x0`–`x31`) to their committed physical registers. Updated **only** on in-order retirement. |
| Commit Wrapper | `commit_stage.sv` | Connects `rob.sv` and `crat.sv`, drives `rob_free_valid`/`rob_preg*` to `free_list` and `rob_squash_valid`/`rob_squash_preg*` to `recovery_buffer`, and exposes retirement trace ports (`commit_valid`, `commit_pc`, `commit_rd`, `commit_data`) for `2-sim/differential/`. |

---

## Verification & Testing

* **Unit testing (`2-sim/unit/ss_ooo_core/commit/`):**
  * `rob_tb.sv` — 2-way allocation, full/empty boundaries, wrap-around across 16 entries, out-of-order completion followed by strictly in-order 2-way retirement, and misprediction squash draining.
  * `crat_tb.sv` — Identity reset mapping, 2-way committed writes, `x0` hardwired guard, and same-cycle WAW priority (`lane b` wins).
* **Integration testing (`2-sim/integration/`):**
  * Pair `commit_stage` with `rename_stage` to confirm committed `old_rd_preg` values return cleanly to `free_list` and squashed `new_rd_preg` values drain through `recovery_buffer` without leaking physical registers.

---

## Interface with the Rest of the Core

* **From Dispatch (`dispatch/`):** Allocates up to 2 entries per cycle carrying `pc`, `rd`, `new_rd_preg`, `old_rd_preg`, `has_rd`, `is_branch`, `is_store`, and `ckpt_id`. Outputs `rob_full` / `rob_ready` for backpressure.
* **From Execute & LSU (`execute/`, `lsu/`):** Marks ROB entries complete out of order via CDB writeback tags.
* **To Rename (`rename/`):**
  * **Commit return:** `rob_free_valid`, `rob_preg0`, `rob_preg1` → `free_list.sv`.
  * **Squash push:** `rob_squash_valid`, `rob_squash_preg0`, `rob_squash_preg1` → `recovery_buffer.sv`.
* **To LSU (`lsu/`):** Signals when store instructions retire so `store_buffer.sv` can drain them to data memory safely.