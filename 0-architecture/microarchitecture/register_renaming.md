# NOVA-RV Register Renaming and Physical Register Management

**Status:** Architecture study / preliminary microarchitecture  
**Component:** NOVA-RV  
**Last updated:** December 2026

## 1. Overview

NOVA-RV uses register renaming to eliminate false register dependencies and enable out-of-order execution.

Architectural registers are mapped to physical registers. The physical register file stores the actual operand values, while the rename structures track the relationship between architectural and physical register identifiers.

The initial design targets a two-wide superscalar processor.

## 2. Register Management Structures

### 2.1 Physical Register File (PRF)

The PRF stores the actual register values.

Instructions read operands from physical registers and write execution results to their newly allocated physical destination registers.

The initial design assumes 48 physical registers.

### 2.2 Speculative Register Alias Table (SRAT)

The SRAT maps each architectural register to its most recently renamed physical register.

It is updated during instruction renaming and represents the speculative register state.

The SRAT is used to identify source operands and determine the current physical destination mapping for subsequent instructions.

### 2.3 Committed Register Alias Table (CRAT)

The CRAT maps each architectural register to the physical register holding its latest committed value.

It is updated during instruction retirement.

The CRAT provides a committed recovery reference when all unretired speculative work must be discarded.

### 2.4 Free List

The free-list tracks physical registers that are available for allocation.

During renaming, the allocator obtains physical register IDs from the free-list. When an instruction retires, its stale destination physical register can be returned to the free-list.

A physical register must not be reused while it is still needed by a committed mapping, a surviving instruction, or another recovery mechanism.

The initial configuration assumes 32 architectural mappings and 48 physical registers, giving 16 initially free physical registers.

## 3. Physical Register Lifecycle

A physical register follows this conceptual lifecycle:

1. **Free:** Available for allocation.
2. **Allocated:** Assigned to an instruction or architectural mapping.
3. **Committed:** Holds a value belonging to the committed architectural state.
4. **Pending reclamation:** Identified as safe to reclaim, but not yet returned to the free-list.
5. **Free:** Available for another allocation.

The transition from allocated to committed occurs at retirement. The previous physical destination becomes reclaimable once it is no longer needed.

## 4. Rename and Retirement

During renaming:

1. Source architectural registers are translated using the SRAT.
2. A new physical destination is allocated when required.
3. The previous physical destination is recorded in the ROB.
4. The SRAT is updated to point to the new physical destination.

During execution, the result is written into the new physical destination in the PRF.

During retirement:

1. The instruction's new physical destination becomes the committed mapping.
2. The CRAT is updated.
3. The stale physical destination is returned to the free-list.

Retirement must not overwrite a younger speculative mapping in the SRAT.

## 5. Branch Recovery

A branch misprediction requires discarding younger instructions while preserving older instructions, including older instructions that have not yet retired.

Restoring the SRAT directly from the CRAT is therefore insufficient for ordinary branch recovery.

The proposed approach is to maintain branch-specific rename checkpoints. A checkpoint captures the speculative rename state associated with a branch.

On a misprediction:

1. Stop accepting instructions from the incorrect path.
2. Flush younger instructions.
3. Restore the SRAT from the appropriate branch checkpoint.
4. Identify the new physical destinations allocated by squashed instructions.
5. Transfer those physical register IDs into the recovery mechanism.
6. Redirect fetch to the correct branch target.

The branch itself and older instructions remain valid.

## 6. Recovery Buffer

A recovery buffer is proposed to temporarily hold physical register IDs reclaimed during branch recovery.

This separates the burst of register reclamation caused by a misprediction from the normal free-list insertion process.

The initial proposal is:

- Recovery buffer capacity: 16 IDs.
- Recovery buffer drain bandwidth: 2 IDs per cycle.
- IDs become allocatable only after being transferred into the free-list.

The recovery mechanism must reclaim the new destinations of squashed instructions, not their stale destinations.

## 7. Initial Free-List Interface Targets

| Interface | Proposed bandwidth |
|---|---:|
| Rename allocation | 2 IDs per cycle |
| Retirement return | 2 IDs per cycle |
| Recovery return | 2 IDs per cycle |

The free-list must correctly handle simultaneous allocations and returns.

The initial policy is to allocate only when sufficient registers are available at the beginning of the cycle. Newly returned registers become available in the following cycle.

If a rename bundle requires more registers than are available, the entire bundle stalls.

Instructions that do not require a physical destination do not consume free-list entries. Writes to architectural register x0 do not allocate a destination.

## 8. Initial Design Parameters

| Parameter | Initial value |
|---|---:|
| Rename width | 2 |
| Retirement width | 2 |
| Architectural mappings | 32 |
| Physical registers | 48 |
| Initially free registers | 16 |
| ROB entries | 16 |
| Recovery buffer capacity | 16 IDs |
| Rename allocation ports | 2 |

These values are initial design targets and remain subject to architectural experiments.

## 9. Open Design Questions

The following decisions remain unresolved:

- Free-list implementation: circular FIFO, bitmap, or another representation.
- Multi-entry FIFO insertion and removal implementation.
- Arbitration and backpressure between retirement and recovery return paths.
- Branch checkpoint storage and checkpoint allocation policy.
- Exact recovery-buffer drain and rename-resumption protocol.
- Handling simultaneous allocation, retirement, and recovery events.
- Reset and initialization behavior.
- Formal invariants for physical register ownership and reclamation.

## 10. Verification Goals

The register-renaming subsystem should eventually verify the following properties:

- No physical register is allocated twice.
- No allocated physical register is returned while still needed.
- No physical register is simultaneously free and allocated.
- The SRAT always identifies the youngest surviving renamed mapping.
- The CRAT always identifies the latest committed mapping.
- Retirement does not overwrite a younger speculative SRAT mapping.
- Branch recovery preserves older instructions and removes younger wrong-path instructions.
- Every reclaimed physical register is eventually made available.
- Free-list occupancy never exceeds its capacity or becomes negative.