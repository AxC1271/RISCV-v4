# Fetch Stage (`fetch/`)

The **Fetch Stage** supplies up to two 32-bit instructions per cycle (`instr_a`, `instr_b`) to `decode/`. It manages the Program Counter (PC), queries the branch predictor, handles misprediction redirects from `execute/`, and houses the hold/shift register required for `rename_stage`'s `split_branch_b` handshake.

---

## Why This Stage Exists

A 2-way superscalar back-end can only approach 2 IPC if the front-end keeps it fed with two instructions per cycle. Integrating dynamic branch prediction and clean redirect/hold logic here keeps the instruction stream smooth across branches, stalls, and split bundles.

---

## Submodules

| Module | File | Description |
| --- | --- | --- |
| Fetch Wrapper | `fetch_stage.sv` | Maintains the PC register (`PC + 8` sequentially, or predicted/redirect target), drives instruction memory reads, holds the bundle on `rename_stall`, and shifts lane `b` into lane `a` when `split_branch_b` is asserted. |
| Branch History Table | `bht.sv` | Table of 2-bit saturating counters (strongly/weakly taken & not-taken) predicting conditional branch direction. *(Can be stubbed as always-not-taken for initial v1 bring-up.)* |
| Branch Target Buffer | `btb.sv` | Small cache storing predicted target PCs indexed by branch PC. Updated on branch resolution from `execute/`. |

---

## Handling `split_branch_b`

When `rename_stage.sv` receives a normal instruction in lane `a` and a branch in lane `b`, it asserts `split_branch_b`. On that cycle, lane `a` advances while `fetch_stage.sv` holds lane `b` and re-presents it as lane `a` on the next cycle so `srat.sv` can take a clean pre-branch checkpoint snapshot.

---

## Verification & Testing

* **Unit testing (`2-sim/unit/ss_ooo_core/fetch/`):**
  * `bht_tb.sv` — Saturating counter state transitions across taken/not-taken training updates.
  * `btb_tb.sv` — Target lookup hits/misses, aliasing/update behavior.
* **Integration testing (`2-sim/integration/`):**
  * `fetch_stage_tb.sv` — Sequential `PC + 8` fetching, `rename_stall` hold, `split_branch_b` lane-`b`-to-lane-`a` shift, and priority of `redirect_valid` over sequential fetch and prediction.

---

## Interface with the Rest of the Core

* **From Instruction Memory (`memory/`):** Reads 64-bit (2-instruction) aligned bundles at `PC`.
* **To Decode (`decode/`):** Outputs `instr_a/b`, `pc_a/b`, and `valid_a/b`.
* **From Rename (`rename/`):** Receives `rename_stall` and `split_branch_b`.
* **From Execute (`execute/`):** Receives `redirect_valid`/`redirect_pc` on mispredictions and branch predictor training updates (`bp_update_*`).