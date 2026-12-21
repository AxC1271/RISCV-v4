# NOVA: Nyquist OoO VLIW Architecture Heterogeneous SoC

A heterogeneous System-on-Chip (SoC) written in SystemVerilog combining an independently designed **2-way superscalar out-of-order RV32IM processor** [\[14\]](#ref-14) with a programmable **4-slot VLIW digital signal processor (DSP)**. An **AXI4-Lite** interconnect [\[16\]](#ref-16) connects the host CPU, DSP, memory, and peripheral controllers.

> **Project Status:** Active development — completing integration testing for the `rename/` stage alongside the `commit/` subsystem and AXI4-Lite interconnect infrastructure.

---

## Motivation: Beyond Static Dual-Issue

My previous 2-way in-order superscalar processor (**RISC-V v3**) raised the theoretical retirement ceiling from **1 IPC to 2 IPC** and reached approximately **1.85 IPC** on a stream of independent ALU instructions.

On real workloads, however, useful instruction-level parallelism is often hidden behind dependencies, branches, and memory latency:

```text
RISC-V v3 (2-way in-order baseline):

Independent ALU:    IPC ≈ 1.85
Bubble Sort:        IPC = 1.00
Matrix:             IPC = 0.88
Fibonacci (Gshare): IPC = 1.23

Theoretical maximum IPC: 2.0
```

An in-order dual-issue core can only inspect adjacent instructions. When an instruction stalls on a dependency, everything younger stalls behind it.

**NOVA (RISC-V v4)** explores two fundamentally different answers to this problem inside the same SoC:

* **Out-of-order superscalar execution (`ss_ooo_core/`):** Hardware discovers and schedules independent instructions dynamically using register renaming, a reorder buffer, and speculative execution with in-order retirement [\[1\]](#ref-1), [\[2\]](#ref-2), [\[4\]](#ref-4), [\[5\]](#ref-5).
* **VLIW execution (`vliw_dsp/`):** Regular DSP kernels often have predictable data dependencies and memory-access patterns. Software explicitly schedules independent operations into 4-slot instruction bundles, trading hardware scheduling complexity for compiler/programmer effort [\[10\]](#ref-10), [\[11\]](#ref-11), [\[12\]](#ref-12).

The central question driving this project is:

> **When is the hardware cost of dynamic scheduling justified, and when can statically scheduled, specialized execution provide better computational efficiency?**

Previous coursework provided experience implementing parts of an out-of-order core. This repository is a separate, ground-up effort to design both the complete CPU microarchitecture and the VLIW DSP, then carry them through verification, performance analysis, and physical implementation.

---

## Architecture Overview

| Feature | Host Core (`ss_ooo_core`) | Accelerator (`vliw_dsp`) |
| --- | --- | --- |
| Architecture | RV32IM 2-way superscalar OoO | Programmable 4-slot VLIW DSP |
| Fetch / Issue Width | 2 instructions / cycle | 4 operation slots / bundle |
| Scheduling | Dynamic (hardware wakeup/select) | Static (software-scheduled bundles) |
| Speculation | Speculative execution, checkpointed SRAT | Non-speculative / deterministic |
| Interconnect | AXI4-Lite master | AXI4-Lite peripheral / slave |
| Verification | Unit, Integration, Differential, Formal | Directed & kernel benchmarks |

---

## Out-of-Order Core Subsystems (`1-verilog_src/ss_ooo_core/`)

The host processor is decomposed into eight modular subsystems designed for isolated unit testing before full-core integration [\[6\]](#ref-6), [\[8\]](#ref-8), [\[19\]](#ref-19):

| Order | Subsystem | Status | Key Modules & Role |
| ---: | --- | --- | --- |
| 1 | **`rename/`** | Integration testing | `free_list.sv`, `srat.sv`, `recovery_buffer.sv`, `rename_stage.sv` — 6-bit physical register allocation (48-entry PRF), 4-checkpoint SRAT, intra-bundle RAW/WAW bypass, branch-in-lane-`b` splitting, and wrong-path recovery FIFO. |
| 2 | **`decode/`** | Integration testing | `decoder.sv`, `decode_stage.sv` — Dual combinational RV32I decoders extracting register indices, sign-extended immediates, operand flags, and branch/memory control signals. |
| 3 | **`commit/`** | Integration testing | `rob.sv`, `crat.sv`, `commit_stage.sv` — 16-entry circular Reorder Buffer for in-order retirement, precise exception/misprediction squash, and Committed RAT state [\[5\]](#ref-5). |
| 4 | **`dispatch/`** | Planned | `dispatch_stage.sv` — Routing and backpressure glue between `rename/`, `commit/`, `issue/`, and `lsu/`. |
| 5 | **`issue/`** | Planned | `issue_queue.sv`, `select_arbiter.sv`, `issue_stage.sv` — Operand ready tracking, CDB tag wakeup, and 2-way instruction select [\[7\]](#ref-7). |
| 6 | **`execute/`** | Planned | `prf.sv`, `alu.sv`, `branch_unit.sv`, `execute_stage.sv` — 48-entry Physical Register File, dual ALUs, branch resolution/redirect, and CDB broadcast. |
| 7 | **`fetch/`** | Planned | `fetch_stage.sv`, `bht.sv`, `btb.sv` — PC generation, instruction memory fetch, `split_branch_b` hold/shift register, and dynamic branch prediction. |
| 8 | **`lsu/`** | Planned | `store_buffer.sv`, `load_queue.sv`, `lsu_stage.sv` — Speculative store buffering, load-to-store forwarding, and memory ordering. |

---

## VLIW DSP Accelerator (`1-verilog_src/vliw_dsp/`)

A programmable, statically scheduled **4-slot VLIW DSP** designed for regular, compute-intensive kernels (e.g., FIR/IIR filtering, dot products, matrix/vector math) where software can expose parallelism deterministically without dynamic scheduling overhead [\[10\]](#ref-10), [\[11\]](#ref-11), [\[12\]](#ref-12), [\[13\]](#ref-13).

| Subsystem | Status | Planned Role & Key Blocks |
| --- | --- | --- |
| **Bundle Fetch & Decode** | Planned | 4-slot instruction bundle fetch, static slot routing, and local instruction memory interface. |
| **Multi-Port Register File** | Planned | Shared register bank supporting parallel operand reads/writes across active VLIW execution slots. |
| **Execution Units** | Planned | Parallel MAC / ALU / load-store / branch slots for single-bundle multi-op throughput. |
| **AXI4-Lite Control Interface** | Planned | Memory-mapped control/status registers (CSRs), kernel start/done handshaking, and scratchpad/data access. |

---

## AXI4-Lite Interconnect & SoC Integration (`1-verilog_src/axi4lite_protocol/`)

An **AXI4-Lite** crossbar/bus fabric [\[16\]](#ref-16) linking the host CPU, VLIW accelerator, memory, and memory-mapped peripherals using the standard five-channel handshake (`AW`, `W`, `B`, `AR`, `R`).

| Component | Role |
| --- | --- |
| **Host Master (`ss_ooo_core`)** | Issues instruction/data reads, committed store writes, and MMIO configuration accesses to the DSP and peripherals. |
| **AXI4-Lite Arbiter / Address Decoder** | Decodes address ranges across SRAM, `vliw_dsp` CSRs/scratchpad, and peripheral slaves; handles backpressure via `VALID`/`READY` handshakes. |
| **Accelerator Slave (`vliw_dsp`)** | Exposes start/stop, status, and data-transfer registers to the RV32IM host core. |
| **Memory & Peripherals** | Instruction/data SRAM and basic memory-mapped I/O (e.g., UART/timer) for bare-metal workloads and benchmarks. |

---

## Verification Strategy (`2-sim/`)

Verification follows a four-tier hierarchy so bugs are caught at the lowest, fastest layer possible:

```text
2-sim/
├── unit/           # Leaf modules tested in isolation (e.g., free_list_tb, srat_tb, recovery_buffer_tb, decoder_tb)
├── integration/    # Subsystem wrappers & handshakes (e.g., rename_stage_tb, decode + rename)
├── differential/   # Full-core RTL vs. golden architectural model comparison at commit time
└── regressions/    # Automated test suites run via the root Makefile to catch regressions
```

Formal verification targets for instruction semantics and invariants will live under `3-formal/`, leveraging tools such as `riscv-formal` [\[17\]](#ref-17).

---

## Repository Structure

```text
RISCV-v4/
├── 0-architecture/     # Microarchitecture specs, diagrams, and design notes
├── 1-verilog_src/      # SystemVerilog RTL
├── 2-sim/              # Unit, integration, differential, and regression testbenches
├── 3-formal/           # Formal verification harnesses (riscv-formal / SymbiYosys)
├── 4-software/         # Bare-metal workloads and DSP kernels
├── 5-performance/      # IPC, CPI, and hardware-cost analysis
├── 6-synthesis/        # Synthesis scripts and reports
├── 7-physical/         # OpenROAD RTL-to-GDSII physical design flow
├── 8-references/       # Diagrams and technical references
└── Makefile            # Top-level build and simulation driver
```

---

## Build & Simulate

Simulation uses **Icarus Verilog (`iverilog -g2012`)** and **`vvp`**, driven from the root `Makefile`.

```bash
# Run unit tests for a subsystem (example: rename)
make unit-free_list
make unit-srat
make unit-recovery_buffer

# Run subsystem integration tests
make int-rename

# Run the automated regression suite
make regression

# Clean build artifacts
make clean
```

*(Targets expand as each subsystem moves from `unit/` → `integration/` → `differential/`.)*

---

## Physical Design & Tooling

Once the RTL stabilizes and passes differential verification, the core and SoC are targeted for an open-source RTL-to-GDSII flow using **OpenROAD** [\[18\]](#ref-18) and the **OSS CAD Suite** (Yosys, SymbiYosys, Icarus Verilog).

---

## References

The following references provide the theoretical foundations, architectural precedents, and technical specifications for NOVA (IEEE format).

### Computer Architecture Textbooks

<a id="ref-1"></a> \[1\] J. L. Hennessy and D. A. Patterson, *Computer Architecture: A Quantitative Approach*, 6th ed. Cambridge, MA, USA: Morgan Kaufmann, 2019. [Publisher](https://shop.elsevier.com/books/computer-architecture/hennessy/978-0-12-811905-1)

<a id="ref-2"></a> \[2\] J. P. Shen and M. H. Lipasti, *Modern Processor Design: Fundamentals of Superscalar Processors*. New York, NY, USA: McGraw-Hill, 2005.

<a id="ref-3"></a> \[3\] S. L. Harris and D. M. Harris, *Digital Design and Computer Architecture: RISC-V Edition*. Morgan Kaufmann, 2021. [Publisher](https://shop.elsevier.com/books/digital-design-and-computer-architecture-risc-v-edition/harris/978-0-12-820064-3)

### Superscalar and Out-of-Order Microarchitecture

<a id="ref-4"></a> \[4\] R. M. Tomasulo, "An efficient algorithm for exploiting multiple arithmetic units," *IBM Journal of Research and Development*, vol. 11, no. 1, pp. 25–33, Jan. 1967, doi: [10.1147/rd.111.0025](https://doi.org/10.1147/rd.111.0025).

<a id="ref-5"></a> \[5\] J. E. Smith and A. R. Pleszkun, "Implementing precise interrupts in pipelined processors," *IEEE Transactions on Computers*, vol. 37, no. 5, pp. 562–573, May 1988, doi: [10.1109/12.4607](https://doi.org/10.1109/12.4607).

<a id="ref-6"></a> \[6\] K. C. Yeager, "The MIPS R10000 superscalar microprocessor," *IEEE Micro*, vol. 16, no. 2, pp. 28–41, Apr. 1996, doi: [10.1109/40.491460](https://doi.org/10.1109/40.491460).

<a id="ref-7"></a> \[7\] S. Palacharla, N. P. Jouppi, and J. E. Smith, "Complexity-effective superscalar processors," in *Proc. 24th Annu. Int. Symp. Computer Architecture (ISCA)*, 1997, pp. 206–218, doi: [10.1145/264107.264201](https://doi.org/10.1145/264107.264201).

<a id="ref-8"></a> \[8\] C. Celio, D. A. Patterson, and K. Asanović, "The Berkeley Out-of-Order Machine (BOOM): An industry-competitive, synthesizable, parameterized RISC-V processor," Univ. of California, Berkeley, Tech. Rep. UCB/EECS-2015-167, Jun. 2015. [Technical Report](https://www2.eecs.berkeley.edu/Pubs/TechRpts/2015/EECS-2015-167.html)

<a id="ref-9"></a> \[9\] C. Celio, P.-F. Chiu, B. Nikolic, D. A. Patterson, and K. Asanović, "BOOM v2: An open-source out-of-order RISC-V core," Univ. of California, Berkeley, Tech. Rep. UCB/EECS-2017-157, Sep. 2017. [Technical Report](https://www2.eecs.berkeley.edu/Pubs/TechRpts/2017/EECS-2017-157.html)

### VLIW Architecture and Digital Signal Processing

<a id="ref-10"></a> \[10\] J. A. Fisher, "Very long instruction word architectures and the ELI-512," in *Proc. 10th Annu. Int. Symp. Computer Architecture (ISCA)*, 1983, pp. 140–150, doi: [10.1145/1067651.801649](https://doi.org/10.1145/1067651.801649).

<a id="ref-11"></a> \[11\] B. R. Rau, "Iterative modulo scheduling: An algorithm for software pipelining loops," in *Proc. 27th Annu. Int. Symp. Microarchitecture (MICRO)*, 1994, pp. 63–74, doi: [10.1145/192724.192731](https://doi.org/10.1145/192724.192731).

<a id="ref-12"></a> \[12\] Texas Instruments, *TMS320C64x/C64x+ DSP CPU and Instruction Set Reference Guide*, doc. SPRU732J, Jul. 2010. [Reference Manual](https://www.ti.com/lit/ug/spru732j/spru732j.pdf)

<a id="ref-13"></a> \[13\] A. V. Oppenheim and R. W. Schafer, *Discrete-Time Signal Processing*, 3rd ed. Upper Saddle River, NJ, USA: Pearson, 2010.

### ISA and SoC Interconnect Specifications

<a id="ref-14"></a> \[14\] RISC-V International, *The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture*, ver. 20240411, Apr. 2024. [Specification](https://docs.riscv.org/reference/isa/v20240411/unpriv/colophon.html)

<a id="ref-15"></a> \[15\] N. Binkert et al., "The gem5 simulator," *ACM SIGARCH Computer Architecture News*, vol. 39, no. 2, pp. 1–7, May 2011, doi: [10.1145/2024716.2024718](https://doi.org/10.1145/2024716.2024718).

<a id="ref-16"></a> \[16\] Arm Ltd., *AMBA AXI and ACE Protocol Specification*, doc. IHI 0022, Arm Architecture Reference Manual. [Specification](https://developer.arm.com/documentation/ihi0022/latest/)

### Verification and Implementation Documentation

<a id="ref-17"></a> \[17\] YosysHQ, "RISC-V Formal documentation." \[Online\]. Available: https://yosyshq.readthedocs.io/projects/riscv-formal/en/latest/.

<a id="ref-18"></a> \[18\] The OpenROAD Project, "OpenROAD documentation." \[Online\]. Available: https://openroad.readthedocs.io/.

<a id="ref-19"></a> \[19\] RISCV-BOOM, "The rename stage," *BOOM Documentation*. \[Online\]. Available: https://docs.boom-core.org/en/latest/sections/rename-stage.html.

### Citation Policy

External literature is cited throughout the architecture documentation using the corresponding reference numbers. Architectural parameters, implementation decisions, and performance claims specific to this repository will be supported by original design-space exploration, RTL simulation, verification, synthesis, and physical implementation results. Existing processor architectures are studied strictly as technical references; NOVA is an independent SystemVerilog implementation.

---

## License

NOVA is licensed under the Apache License, Version 2.0. See [LICENSE](LICENSE) for details.