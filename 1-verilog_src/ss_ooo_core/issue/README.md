# Issue Stage (`issue/`)

The **Issue Stage** performs dynamic instruction scheduling—the core mechanism that enables out-of-order execution. It holds dispatched instructions until their source operands are ready, wakes them up as results broadcast on the Common Data Bus (CDB), and selects up to 2 ready instructions per cycle to send to `execute/`.

---

## Why This Stage Exists

Even after register renaming eliminates WAW and WAR hazards, instructions still have true **RAW** data dependencies. Rather than stalling the whole pipeline behind one waiting instruction, the Issue Queue lets independent younger instructions wake up and issue as soon as their physical register tags are ready.

---

## Submodules

| Module | File | Description |
| --- | --- | --- |
| Issue Queue | `issue_queue.sv` | Stores dispatched instructions along with source tags (`preg1`, `preg2`), source ready bits, destination tag (`new_rd_preg`), and ROB index. Implements **wakeup** by comparing incoming CDB broadcast tags against every waiting entry's source tags. |
| Select Arbiter | `select_arbiter.sv` | Scans the ready vector and picks up to 2 ready instructions per cycle (e.g., oldest-first or round-robin) without double-issuing the same entry. |
| Issue Wrapper | `issue_stage.sv` | Connects `issue_queue.sv` and `select_arbiter.sv`, manages free/full backpressure (`iq_ready`), and squashes wrong-path entries on branch misprediction. |

---

## Verification & Testing

* **Unit testing (`2-sim/unit/ss_ooo_core/issue/`):**
  * `issue_queue_tb.sv` — Tests allocation, full/empty stalls, CDB tag wakeup (including back-to-back wakeup on both `preg1` and `preg2`), and selective squash on misprediction.
  * `select_arbiter_tb.sv` — Verifies 0, 1, and 2 ready selections, confirms no entry is picked twice in the same cycle, and checks arbitration fairness/priority.
* **Integration testing (`2-sim/integration/`):**
  * `issue_stage_tb.sv` — Exercises dispatch → wakeup → select → deallocate loops across multiple cycles with concurrent CDB broadcasts and branch squashes.

---

## Interface with the Rest of the Core

* **From Dispatch (`dispatch/`):** Receives up to 2 renamed instructions per cycle (`preg1/2`, `has_rs1/2`, `new_rd_preg`, `rob_idx`, decoded control/imm). Returns `iq_ready`.
* **From Execute / LSU (CDB):** Receives broadcast writeback tags (`cdb_valid[1:0]`, `cdb_preg[1:0]`) to wake up waiting source operands.
* **From Execute (`execute/`):** Receives misprediction squash signals to invalidate younger wrong-path entries.
* **To Execute (`execute/`):** Sends up to 2 selected instructions per cycle to read the PRF and enter the functional units.