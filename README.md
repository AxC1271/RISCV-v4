# Heterogeneous RISC-V + VLIW DSP SoC

*A study of dynamically scheduled and statically scheduled instruction-level parallelism.*

This is a heterogeneous system-on-chip (SoC) project written in SystemVerilog. The target architecture combines an independently designed, two-way superscalar out-of-order RV32I processor with a programmable, four-slot VLIW digital signal processor. A Wishbone interconnect connects the host, DSP, memory and peripheral controllers.

**Project status:** Architecture definition and initial development.

## Motivation

My previous two-way in-order superscalar processor (RISC-V v3) achieved approximately 1.85 IPC on a stream of independent ALU instructions, against a theoretical maximum of 2 IPC.

However, useful instruction-level parallelism is not always visible in adjacent instructions.

An out-of-order processor addresses this limitation through register renaming, dynamic instruction scheduling, speculative execution and in-order architectural retirement.

Digital signal processing presents a different opportunity. Regular numerical kernels often have predictable data dependencies and memory-access patterns. A VLIW processor can encode independent operations within the same instruction bundle, moving much of the scheduling responsibility from hardware to software.

These architectures represent two fundamentally different approaches to exploiting instruction-level parallelism.

- **Out-of-order superscalar execution:** Hardware discovers and schedules independent instructions dynamically.
- **VLIW execution:** Software explicitly schedules independent operations into parallel instruction bundles.

This project explores the following question:

**When is the hardware cost of dynamic scheduling justified, and when can statically scheduled, specialized execution provide better computational efficiency?**

Previous coursework provided experience implementing portions of an out-of-order processor. This repository is a separate effort to design the complete CPU microarchitecture and DSP from scratch.

The broader objective is not simply to build a more complicated processor, but to investigate which architectural mechanisms translate into useful performance once their implementation costs are considered.

---

## License

RISCV-v4 is licensed under the Apache License, Version 2.0.

See [LICENSE](LICENSE) for details.

---