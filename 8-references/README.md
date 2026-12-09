# References

The following references provide the theoretical foundations,
architectural precedents, and technical specifications for Chimera.
References are provided in IEEE format.

The literature covers superscalar out-of-order execution, register
renaming, dynamic instruction scheduling, VLIW architectures,
digital signal processing, verification, and physical implementation.

## Computer Architecture Textbooks

<a id="ref-1"></a>
[1] J. L. Hennessy and D. A. Patterson, *Computer Architecture: A Quantitative Approach*, 6th ed. Cambridge, MA, USA: Morgan Kaufmann, 2019.
[Publisher](https://shop.elsevier.com/books/computer-architecture/hennessy/978-0-12-811905-1)

<a id="ref-2"></a>
[2] J. P. Shen and M. H. Lipasti, *Modern Processor Design: Fundamentals of Superscalar Processors*. New York, NY, USA: McGraw-Hill, 2005.

<a id="ref-3"></a>
[3] S. L. Harris and D. M. Harris, *Digital Design and Computer Architecture: RISC-V Edition*. Morgan Kaufmann, 2021.
[Publisher](https://shop.elsevier.com/books/digital-design-and-computer-architecture-risc-v-edition/harris/978-0-12-820064-3)

## Superscalar and Out-of-Order Microarchitecture

<a id="ref-4"></a>
[4] R. M. Tomasulo, "An efficient algorithm for exploiting multiple arithmetic units," *IBM Journal of Research and Development*, vol. 11, no. 1, pp. 25–33, Jan. 1967, doi: [10.1147/rd.111.0025](https://doi.org/10.1147/rd.111.0025).

<a id="ref-5"></a>
[5] J. E. Smith and A. R. Pleszkun, "Implementing precise interrupts in pipelined processors," *IEEE Transactions on Computers*, vol. 37, no. 5, pp. 562–573, May 1988, doi: [10.1109/12.4607](https://doi.org/10.1109/12.4607).

<a id="ref-6"></a>
[6] K. C. Yeager, "The MIPS R10000 superscalar microprocessor," *IEEE Micro*, vol. 16, no. 2, pp. 28–41, Apr. 1996, doi: [10.1109/40.491460](https://doi.org/10.1109/40.491460).

<a id="ref-7"></a>
[7] S. Palacharla, N. P. Jouppi, and J. E. Smith, "Complexity-effective superscalar processors," in *Proceedings of the 24th Annual International Symposium on Computer Architecture (ISCA)*, 1997, pp. 206–218, doi: [10.1145/264107.264201](https://doi.org/10.1145/264107.264201).

<a id="ref-8"></a>
[8] C. Celio, D. A. Patterson, and K. Asanović, "The Berkeley Out-of-Order Machine (BOOM): An industry-competitive, synthesizable, parameterized RISC-V processor," University of California, Berkeley, Berkeley, CA, USA, Tech. Rep. UCB/EECS-2015-167, Jun. 2015.
[Technical Report](https://www2.eecs.berkeley.edu/Pubs/TechRpts/2015/EECS-2015-167.html)

<a id="ref-9"></a>
[9] C. Celio, P.-F. Chiu, B. Nikolic, D. A. Patterson, and K. Asanović, "BOOM v2: An open-source out-of-order RISC-V core," University of California, Berkeley, Berkeley, CA, USA, Tech. Rep. UCB/EECS-2017-157, Sep. 2017.
[Technical Report](https://www2.eecs.berkeley.edu/Pubs/TechRpts/2017/EECS-2017-157.html)

## VLIW Architecture and Digital Signal Processing

<a id="ref-10"></a>
[10] J. A. Fisher, "Very long instruction word architectures and the ELI-512," in *Proceedings of the 10th Annual International Symposium on Computer Architecture (ISCA)*, 1983, pp. 140–150, doi: [10.1145/1067651.801649](https://doi.org/10.1145/1067651.801649).

<a id="ref-11"></a>
[11] B. R. Rau, "Iterative modulo scheduling: An algorithm for software pipelining loops," in *Proceedings of the 27th Annual International Symposium on Microarchitecture (MICRO)*, 1994, pp. 63–74, doi: [10.1145/192724.192731](https://doi.org/10.1145/192724.192731).

<a id="ref-12"></a>
[12] Texas Instruments, *TMS320C64x/C64x+ DSP CPU and Instruction Set Reference Guide*, document SPRU732J, Jul. 2010.
[Reference Manual](https://www.ti.com/lit/ug/spru732j/spru732j.pdf)

<a id="ref-13"></a>
[13] A. V. Oppenheim and R. W. Schafer, *Discrete-Time Signal Processing*, 3rd ed. Upper Saddle River, NJ, USA: Pearson, 2010.

## ISA and SoC Interconnect Specifications

<a id="ref-14"></a>
[14] RISC-V International, *The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture*, ver. 20240411, Apr. 2024.
[Specification](https://docs.riscv.org/reference/isa/v20240411/unpriv/colophon.html)

<a id="ref-15"></a>
[15] N. Binkert et al., "The gem5 simulator," *ACM SIGARCH Computer Architecture News*, vol. 39, no. 2, pp. 1–7, May 2011, doi: [10.1145/2024716.2024718](https://doi.org/10.1145/2024716.2024718).

<a id="ref-16"></a>
[16] OpenCores, *WISHBONE System-on-Chip (SoC) Interconnection Architecture for Portable IP Cores*, rev. B.4, 2010.
[Specification](https://cdn.opencores.org/downloads/wbspec_b4.pdf)

## Verification and Implementation Documentation

<a id="ref-17"></a>
[17] YosysHQ, "RISC-V Formal documentation." [Online].
Available: https://yosyshq.readthedocs.io/projects/riscv-formal/en/latest/.

<a id="ref-18"></a>
[18] The OpenROAD Project, "OpenROAD documentation." [Online].
Available: https://openroad.readthedocs.io/.

<a id="ref-19"></a>
[19] RISCV-BOOM, "The rename stage," *BOOM Documentation*. [Online].
Available: https://docs.boom-core.org/en/latest/sections/rename-stage.html.

---

## Citation Policy

External literature is cited throughout the architecture documentation
using the corresponding reference numbers.

Architectural parameters, implementation decisions, and performance
claims specific to this repo will be supported by original design-space
exploration, RTL simulation, verification, synthesis, and physical
implementation results.

Existing processor architectures are studied as technical references.
My project is just an independent SystemVerilog implementation.