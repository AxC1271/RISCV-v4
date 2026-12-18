# Decode Stage (`decode/`)

The **Decode Stage** translates raw 32-bit RV32I instruction words delivered by `fetch/` into structured architectural register indices, sign-extended immediates, and control flags needed by `rename/`, `issue/`, `execute/`, and `lsu/`.

Because the core is **2-way superscalar**, `decode/` decodes up to two instructions per cycle (lane `a` and lane `b`) in parallel using purely combinational logic.

---

## Why the Decode Stage Exists

Raw RISC-V machine code packs opcodes, register specifiers, `funct3`/`funct7` fields, and scrambled immediate bits into 32-bit words. Downstream stages shouldn't have to repeatedly unpack those bits:

* **`rename/`** needs clean `rs1`, `rs2`, `rd` indices plus `has_rd` and `is_branch` flags to know when to allocate physical registers, save SRAT checkpoints, or split a branch-in-lane-`b` bundle.
* **`issue/`** needs `has_rs1` and `has_rs2` so it only waits on physical register dependencies that an instruction actually reads.
* **`execute/` & `lsu/`** need pre-decoded `alu_op`, `imm`, `use_imm`, `funct3`, and memory/jump flags (`is_load`, `is_store`, `is_jal`, `is_jalr`, `is_lui`, `is_auipc`).

---

## Submodules

### 1. `decoder.sv` (Single-Instruction Decoder)
Purely combinational decoder for one 32-bit RV32I instruction.

* **Extracts:** `rs1`, `rs2`, `rd`, `funct3`, and sign-extended immediates (I, S, B, U, and J formats).
* **Generates rename flags:** `has_rs1`, `has_rs2`, `has_rd`, `is_branch`.
* **Generates execution/memory flags:** `alu_op`, `use_imm`, `is_load`, `is_store`, `is_jal`, `is_jalr`, `is_lui`, `is_auipc`, and `illegal_instr`.

#### Supported RV32I Opcodes

| Opcode (`[6:0]`) | Format | Instructions | `has_rs1` | `has_rs2` | `has_rd` | `is_branch` |
|---|---|---|---|---|---|---|
| `7'b0110011` | R-type | ADD, SUB, AND, OR, XOR, SLL, SRL, SRA, SLT, SLTU | 1 | 1 | 1 | 0 |
| `7'b0010011` | I-type ALU | ADDI, ANDI, ORI, XORI, SLTI, SLTIU, SLLI, SRLI, SRAI | 1 | 0 | 1 | 0 |
| `7'b0000011` | I-type Load | LB, LH, LW, LBU, LHU | 1 | 0 | 1 | 0 |
| `7'b0100011` | S-type Store | SB, SH, SW | 1 | 1 | 0 | 0 |
| `7'b1100011` | B-type Branch | BEQ, BNE, BLT, BGE, BLTU, BGEU | 1 | 1 | 0 | 1 |
| `7'b1101111` | J-type | JAL | 0 | 0 | 1 | 0 |
| `7'b1100111` | I-type | JALR | 1 | 0 | 1 | 1 |
| `7'b0110111` | U-type | LUI | 0 | 0 | 1 | 0 |
| `7'b0010111` | U-type | AUIPC | 0 | 0 | 1 | 0 |

### 2. `decode_stage.sv` (2-Way Wrapper)
Instantiates two `decoder` modules side-by-side (`u_dec_a` for the older instruction, `u_dec_b` for the younger instruction) and passes their outputs forward with per-lane valid bits.

* **Bubble/stall handling:** Propagates `valid_a` / `valid_b` from `fetch/` to `rename/` and holds the bundle on `rename_stall`.
* **Branch-in-lane-`b` splitting:** Coordinates with `fetch/` when `rename_stage` asserts `split_branch_b`, allowing lane `a` to advance while lane `b` is re-presented as lane `a` on the next cycle.

---

## Verification & Testing

Tests live in `2-sim/` following the standard pyramid:

* **Unit testing (`2-sim/unit/decoder_tb.sv`):**
  * Exercises one representative instruction from every RV32I format (R, I-ALU, Load, S, B, J, JALR, U).
  * Verifies sign-extension on negative immediates across I, S, B, and J formats.
  * Checks `funct3`/`funct7` disambiguation (e.g., `ADD` vs. `SUB`, `SRLI` vs. `SRAI`).
  * Confirms `has_rd == 0` on stores and branches, `is_branch == 1` on branches/JALR, and `illegal_instr == 1` on unknown opcodes.
* **Integration testing (`2-sim/integration/`):**
  * Once `rename_stage_tb.sv` is complete, `decode_stage` can be wired straight into `rename_stage` to verify real RV32I instruction pairs driving `alloc_req`, RAW/WAW bypass, and `split_branch_b`.

  ---

  ## Interface with the Rest of the Core

* Upstream (fetch/): Supplies up to two 32-bit instructions (instr_a, instr_b) and their valid flags.

* Downstream (rename/): Consumes valid, rs1, rs2, rd, has_rd, and is_branch directly, while returning rename_stall and split_branch_b.

* Downstream (dispatch/ → issue/, execute/, lsu/): Receives the remaining decoded control fields and immediates alongside the renamed physical register tags.