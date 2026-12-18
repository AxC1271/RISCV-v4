# Dispatch Stage (`dispatch/`)

The **Dispatch Stage** is the routing and backpressure layer between **Rename** and the out-of-order execution back-end. It ensures every instruction advancing out of `rename_stage` has a reserved slot in all required downstream queues before committing the bundle.

---

## Why This Stage Exists

In a 2-way superscalar OoO core, Rename must not allocate physical registers or update the SRAT if the Reorder Buffer, Issue Queue, or Load/Store Unit cannot accept the bundle. Centralizing ready/full checks inside `dispatch_stage.sv` keeps `rename_stage.sv` decoupled from the internal sizing of downstream queues.

---

## Submodules

| Module | File | Description |
| --- | --- | --- |
| Dispatch Wrapper | `dispatch_stage.sv` | Combinational router and backpressure aggregator. Checks `rob_ready`, `iq_ready`, and `lsu_ready` to drive `downstream_stall` back to `rename_stage.sv`, and steers renamed bundles into `commit/`, `issue/`, and `lsu/`. |

---

## Routing Rules

* **All valid instructions** allocate an entry in **`commit/` (ROB)** to preserve program order.
* **ALU, branch, and jump instructions** dispatch into **`issue/` (Issue Queue)** for dynamic wakeup and select.
* **Load and store instructions** dispatch into **`lsu/`** (and optionally into `issue/` for address calculation) along with their assigned ROB index.
* **All-or-nothing backpressure:** If any required destination queue cannot accept the current bundle, `downstream_stall` asserts to hold `rename_stage` cleanly.

---

## Verification & Testing

* **Unit testing (`2-sim/unit/ss_ooo_core/dispatch/`):**
  * `dispatch_stage_tb.sv` — Exercises independent and mixed ALU/load/store bundles, verifies `downstream_stall` asserts whenever any single downstream queue reports full, and checks that valid signals are properly gated on stalls or `ckpt_restore`.
* **Integration testing (`2-sim/integration/`):**
  * Wire `rename_stage` → `dispatch_stage` → stubbed/real `rob` and `issue_queue` handshakes to verify zero dropped or duplicated instructions under backpressure.

---

## Interface with the Rest of the Core

* **Upstream (`rename/`):** Receives `out_valid_a/b`, physical register tags (`preg1/2`, `new_rd_preg`, `old_rd_preg`), `out_ckpt_id`, and decoded control metadata. Returns `downstream_stall`.
* **Downstream (`commit/`, `issue/`, `lsu/`):** Drives allocation valids and payloads into the ROB, Issue Queue, and Load/Store Unit while monitoring their ready/full signals.