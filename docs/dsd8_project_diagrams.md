# DSD-8 Project Architecture Diagrams

This guide walks through the processor from assembly source to board-level
signals. It is intended as a companion to the RTL, not a replacement for the
ISA specification. The diagrams describe the current implementation; where a
template comment disagrees with executable RTL, trust the RTL and the tests.

## Contents

1. [Project at a glance](#1-project-at-a-glance)
2. [Top-level hardware integration](#2-top-level-hardware-integration)
3. [CPU datapath and module connections](#3-cpu-datapath-and-module-connections)
4. [Instruction word and decode](#4-instruction-word-and-decode)
5. [Register, memory, and writeback paths](#5-register-memory-and-writeback-paths)
6. [ALU, flags, and conditional branches](#6-alu-flags-and-conditional-branches)
7. [Control states and instruction timing](#7-control-states-and-instruction-timing)
8. [I/O map and ready handshake](#8-io-map-and-ready-handshake)
9. [JTAG-style debug add-on](#9-jtag-style-debug-add-on)
10. [Assembly, simulation, and verification pipeline](#10-assembly-simulation-and-verification-pipeline)
11. [Project file map](#11-project-file-map)
12. [Current boundaries and useful commands](#12-current-boundaries-and-useful-commands)

## 1. Project at a glance

The project has two related flows: programs are assembled and simulated in
software, while the same machine-code image is executed by the Verilog CPU.
The conformance runner compares the software reference trace with the RTL
trace.

```mermaid
flowchart LR
    ASM["Assembly source<br/>tests/conformance/*.asm"] --> ASSEMBLER["Assembler<br/>tools/dsd8asm.py"]
    ASSEMBLER --> HEX["Machine-code image<br/>.hex"]
    HEX --> IMEM["RTL instruction memory"]
    IMEM --> CPU["DSD-8 Verilog CPU"]
    CPU --> DUTTRACE["RTL retire trace"]
    HEX --> GOLDSIM["Golden ISA simulator<br/>tools/dsd8sim.py"]
    GOLDSIM --> GOLDTRACE["Reference trace"]
    DUTTRACE --> DIFF["Trace comparison"]
    GOLDTRACE --> DIFF
    DIFF --> RESULT["PASS or first mismatch"]
    CPU --> BOARD["Board-facing I/O"]
    CPU --> DEBUG["Optional TAP debugger"]
```

The golden simulator models architectural instruction behavior. It does not
reproduce the clock-by-clock delay of an I/O peripheral; the RTL testbench and
the `SLOW_ECHO` peripheral exercise that timing separately.

## 2. Top-level hardware integration

The instruction memory is outside the CPU module boundary. Both top-level
designs connect its 9-bit address and 16-bit instruction word to the CPU.
`dsd8_top` is the ordinary board design. `dsd8_debug_top` uses the debug-capable
CPU implementation and adds TCK/TMS/TDI/TDO pins.

```mermaid
flowchart TB
    subgraph NORMAL["Normal board design: dsd8_top"]
        NCLK["clk / rst_n"] --> NCPU["dsd8_cpu"]
        NIMAGE["IMAGE parameter or +IMAGE"] --> NIMEM["instr_memory<br/>512 x 16"]
        NCPU -->|"imem_addr[8:0]"| NIMEM
        NIMEM -->|"imem_data[15:0]"| NCPU
        NCPU -->|"io_port, io_wdata, io_rd, io_wr"| NIO["io_bus"]
        NIO -->|"io_rdata, io_ready"| NCPU
        NBOARD["switches, buttons"] --> NIO
        NIO -->|"LEDs, seven-segment"| NBOARDOUT["leds, seg, an"]
        NHALT["halted"] <-- NCPU
    end
    subgraph DEBUG["Debug board design: dsd8_debug_top"]
        DCLK["clk / rst_n"] --> DCPU["dsd8_cpu_impl"]
        DIMAGE["IMAGE parameter or +IMAGE"] --> DIMEM["instr_memory<br/>512 x 16"]
        DCPU -->|"imem_addr[8:0]"| DIMEM
        DIMEM -->|"imem_data[15:0]"| DCPU
        DCPU --> DIO["io_bus and board I/O"]
        DTAP["dsd8_debug_tap"] <-->|"debug commands and status"| DCPU
        DPINS["tck, tms, tdi"] --> DTAP
        DTAP -->|"tdo"| DPINS
        DHALT["halted"] <-- DCPU
    end
```

The ordinary `dsd8_cpu` wrapper ties all debug controls inactive and keeps its
external interface stable. The optional debug top connects the TAP directly to
the debug-capable implementation.

In the simulation harness, `io_bus` is connected to
`sim/peripherals.v`. In the board tops, the peripheral return data is tied to
zero and peripheral ready is tied high; the reference UART, timer, and
`SLOW_ECHO` models are simulation models, not instantiated board hardware.

## 3. CPU datapath and module connections

The design is a compact, single-issue CPU. The 9-bit program counter addresses
instruction memory; decode fields select registers and operations; the ALU,
data memory, and I/O bus supply potential results; control selects the writeback
source and state updates.

```mermaid
flowchart LR
    PC["prog_counter<br/>PC[8:0]"] -->|"imem_addr"| IMEM["instr_memory<br/>outside CPU"]
    IMEM -->|"imem_data[15:0]"| DEC["instr_decoder"]
    DEC -->|"opcode, rd, rs1, rs2"| REG["register_file<br/>8 x 8, 2 reads"]
    DEC -->|"imm8, addr9, cond, port, io_dir"| CTRL["control_unit"]
    REG -->|"rf_rd1, rf_rd2"| ALU["ALU"]
    ALU -->|"result, Z/N/C/V"| FLAGS["flags_reg"]
    FLAGS -->|"current flags"| CTRL
    REG -->|"address / store data"| DMEM["data_memory<br/>256 x 8"]
    DMEM -->|"mem_rdata"| WB["writeback mux"]
    ALU -->|"alu_result"| WB
    DEC -->|"imm8"| WB
    IO["I/O bus<br/>outside CPU"] -->|"io_rdata"| WB
    WB -->|"rf_wdata"| REG
    CTRL -->|"pc_en, pc_load"| PC
    DEC -->|"addr9 target"| PC
    CTRL -->|"rf_we, mem_we, flags_we"| REG
    CTRL -->|"mem_we"| DMEM
    CTRL -->|"io_rd / io_wr"| IO
    CTRL -->|"wb_sel"| WB
    REG -. "debug snapshots" .-> DEBUG["debug register / trace capture"]
    PC -. "retire PC" .-> DEBUG
    DEC -. "retire instruction" .-> DEBUG
```

The `imem_data` and `io_*` connections cross the CPU boundary. In the board
tops and conformance harness, those signals are wired to separate instruction
memory and I/O bus modules.

At each completed instruction, the CPU can also expose a retire record:
current PC, instruction word, register write, data-memory write, and flags.
The conformance testbench uses this record to build the RTL trace.

## 4. Instruction word and decode

Every instruction is 16 bits. The decoder extracts fields directly; some
fields overlap because the instruction formats reuse bit positions. The
opcode determines which extracted fields are meaningful.

```text
Bit:    15 14 13 12 | 11 10  9 |  8  7  6 |  5  4  3 |  2  1  0
        +------------+----------+----------+----------+----------+
Fields:|   opcode   |    rd    |   rs1    |   rs2    |          |
        +------------+----------+----------+----------+----------+

Decoder also exposes:
  imm8  = instr[7:0]       addr9 = instr[8:0]
  cond  = instr[11:9]      port  = instr[7:0]
  io_dir = instr[8]        (0 = IN, 1 = OUT)
```

| Opcode | Mnemonic(s) | Main operands / behavior |
|---|---|---|
| `0` | NOP | No architectural change |
| `1` | LDI | `rd`, unsigned 8-bit immediate |
| `2` | LD | `rd <- data_memory[R(rs1)]` |
| `3` | ST | `data_memory[R(rs1)] <- R(rd)`; the encoded `rd` field is the store source |
| `4` | ADD | `rd <- R(rs1) + R(rs2)` |
| `5` | SUB | `rd <- R(rs1) - R(rs2)` |
| `6` | AND | `rd <- R(rs1) & R(rs2)` |
| `7` | OR | `rd <- R(rs1) \| R(rs2)` |
| `8` | XOR | `rd <- R(rs1) ^ R(rs2)` |
| `9` | SHL | `rd <- R(rs1) << 1` |
| `A` | SHR | Logical right shift: `rd <- R(rs1) >> 1` |
| `B` | CMP | Set flags from `R(rs1) - R(rs2)`; do not write a register |
| `C` | JMP | Load PC from `instr[8:0]` |
| `D` | BEQ/BNE/BCS/BCC/BMI/BPL/BVS/BVC | Conditional branch using `cond=instr[11:9]` |
| `E` | IN / OUT | `io_dir=0`: input to `rd`; `io_dir=1`: output `rd` to `port` |
| `F` | HLT | Halt the processor |

For register-register arithmetic, the 3-bit register indices address R0-R7.
`LDI` uses `instr[7:0]` as an unsigned immediate. `JMP` and branches use a
9-bit absolute instruction address. The assembler also accepts `MOV` and
`NOT` as conveniences: it emits OR-with-self for MOV and XOR for NOT when the
caller supplies a register containing `0xFF`.

## 5. Register, memory, and writeback paths

```mermaid
flowchart TB
    IR["Decoded instruction fields"] --> RA1["Read address 1 = rs1"]
    IR --> RA2MUX{"Second read address"}
    RA2MUX -->|"ST or I/O opcode E"| RD["rd field"]
    RA2MUX -->|"otherwise"| RS2["rs2 field"]
    RA1 --> RF["Register file<br/>8 registers x 8 bits"]
    RD --> RF
    RS2 --> RF
    RF -->|"rf_rd1 / rf_rd2"| OPERANDS["Operand values"]
    OPERANDS --> ALU["ALU input A/B"]
    OPERANDS --> DM["Data memory<br/>addr=rf_rd1<br/>write data=rf_rd2"]
    IR --> IMM["imm8"]
    DM --> WBMUX{"Writeback select"}
    ALU --> WBMUX
    IMM --> WBMUX
    IORDATA["io_rdata"] --> WBMUX
    WBMUX -->|"00 ALU<br/>01 data memory<br/>10 immediate<br/>11 I/O"| RF
    CTRL["Control unit"] -->|"rf_we / wb_sel"| WBMUX
    CTRL -->|"rf_we"| RF
```

- The register file has two combinational read ports and one clocked write
  port. All eight registers are synchronously cleared to zero on reset.
- The source selector uses the `rd` field for ST and opcode E; for other
  operations it uses `rs2`. The first register read address is `rs1`.
- The 256-byte data memory is read combinationally and written on a clock edge.
  Its initialization loop sets every byte to zero at simulation/FPGA
  initialization.
- The writeback mux has four sources: ALU, data memory, immediate, and I/O.
  The control unit enables register writes only for instructions that need
  them. OUT uses opcode E too, so the CPU suppresses its register write.
- Loads and stores use register-indirect addressing: the byte in `rs1` is the
  data-memory address. No separate immediate offset is added.

## 6. ALU, flags, and conditional branches

The ALU receives the instruction opcode directly. Its four flag outputs are
ordered `{Z,N,C,V}` and the flags register changes only when `flags_we` is
asserted.

| Operation | Result | Carry | Overflow |
|---|---|---|---|
| ADD | 8-bit sum | 9th sum bit | Signed addition overflow |
| SUB / CMP | 8-bit difference | 1 means no borrow | Signed subtraction overflow |
| AND / OR / XOR | Bitwise result | 0 | 0 |
| SHL | `{a[6:0], 0}` | Original bit 7 | 0 |
| SHR | `{0, a[7:1]}` | Original bit 0 | 0 |

For all these operations, `Z=1` when the result is zero and `N=result[7]`.
Logical and shift operations set `V=0`; shifts copy the shifted-out bit to C.
CMP computes subtraction flags but does not write the difference to a register.
Instructions other than ADD, SUB, AND, OR, XOR, SHL, SHR, and CMP preserve the
previous flags.

```mermaid
flowchart LR
    A["ALU operands"] --> OP{"Operation"}
    OP --> RES["8-bit result"]
    OP --> C["Carry"]
    OP --> V["Overflow"]
    RES --> Z["Z = result equals zero"]
    RES --> N["N = result bit 7"]
    Z --> PACK["{Z,N,C,V}"]
    N --> PACK
    C --> PACK
    V --> PACK
    PACK --> EN["flags_we?"]
    EN -->|"yes"| FR["flags_reg updated"]
    EN -->|"no"| KEEP["Previous flags retained"]
    FR --> BRANCH["Conditional branch decision"]
    KEEP --> BRANCH
```

The branch condition encoding and the flag bit tested are:

| `cond` | Mnemonic | Taken when |
|---|---|---|
| `000` | BEQ | Z = 1 |
| `001` | BNE | Z = 0 |
| `010` | BCS | C = 1 |
| `011` | BCC | C = 0 |
| `100` | BMI | N = 1 |
| `101` | BPL | N = 0 |
| `110` | BVS | V = 1 |
| `111` | BVC | V = 0 |

```mermaid
flowchart TD
    PC["Current 9-bit PC"] --> NEXT["Sequential target = PC + 1<br/>wraps at 512"]
    INSTR["Decoded opcode / addr9 / cond"] --> DECIDE{"JMP or branch?"}
    FLAGS["Current Z,N,C,V"] --> COND{"Branch condition true?"}
    DECIDE -->|"JMP"| LOAD["Load addr9"]
    DECIDE -->|"conditional branch"| COND
    COND -->|"yes"| LOAD
    COND -->|"no"| NEXT
    DECIDE -->|"ordinary instruction"| NEXT
    LOAD --> PCNEXT["prog_counter"]
    NEXT --> PCNEXT
    PCNEXT -->|"pc_en"| PC
```

## 7. Control states and instruction timing

Ordinary instructions use the RUN state. I/O first transitions into IO_WAIT;
the CPU holds its PC and does not retire until the bus reports ready. HLT
transitions to STOPPED.

```mermaid
stateDiagram-v2
    [*] --> RUN: reset
    RUN --> RUN: non-I/O instruction completes / retire
    RUN --> IO_WAIT: opcode E detected
    IO_WAIT --> IO_WAIT: io_ready = 0 / hold PC, no retire
    IO_WAIT --> RUN: io_ready = 1 / write result if IN, advance PC, retire
    RUN --> STOPPED: opcode F (HLT)
    STOPPED --> STOPPED: remain halted until reset
```

```mermaid
sequenceDiagram
    participant PC as Program counter
    participant CU as Control unit
    participant CPU as CPU I/O interface
    participant BUS as io_bus
    participant PER as Peripheral
    Note over PC,PER: An IN/OUT instruction is first recognized in RUN
    CU->>CU: Enter IO_WAIT
    CU->>CPU: Assert I/O request in IO_WAIT
    CPU->>BUS: Port, direction, and write data
    BUS->>PER: Forward peripheral request when port >= 0x20
    PER-->>BUS: Ready low while operation is pending
    BUS-->>CPU: io_ready = 0
    CPU->>CPU: Hold PC and suppress retire/writeback
    PER-->>BUS: Ready high when request completes
    BUS-->>CPU: io_ready = 1 and read data
    CPU->>PC: Advance PC
    CPU->>CPU: IN writes register; OUT does not
    CPU-->>CU: Retire exactly once
```

The bus treats unimplemented or board-mapped ports as immediately ready, so
they cannot stall forever. Debug halt also gates execution, I/O-ready
observation, register writes, memory writes, and PC advancement.

## 8. I/O map and ready handshake

The CPU emits an 8-bit port number, write data, read/write request, and receives
read data plus `io_ready`. `io_bus` handles the board register ports directly
and forwards ports at or above `0x20` to the peripheral interface.

| Port | Direction | Meaning / current behavior |
|---|---|---|
| `0x00` | Read | 8 switch inputs |
| `0x01` | Read | 5 button inputs, zero-extended |
| `0x02` | Write | 8 LED output register |
| `0x10` | Write | Seven-segment value register |
| `0x11` | Write | Seven-segment enable register |
| `0x20` | Write | Simulated UART transmit; accepted immediately |
| `0x21` | Read | Simulated UART receive; current reference model returns zero |
| `0x22` | Read | Simulated UART status; current model returns zero |
| `0x30` | Read | Simulated timer counter |
| `0x31` | Write | Timer control: bit 0 enables; bit 1 clears |
| `0x40` | Read/write | Simulated SLOW_ECHO value; request may wait 0-7 cycles |
| Other unmapped ports | Read/write | Read zero, discard writes, report ready |

Reads from unassigned board-port locations return zero. Writes to them are
ignored. A request to a peripheral port is considered ready when that
peripheral's `periph_ready` is high. With no outstanding request, `io_ready`
is high.

## 9. JTAG-style debug add-on

The optional debugger is a TAP-based internal control/status path. TCK-domain
scan commands produce control signals; single-bit commands cross through
two-flop synchronizers, while the breakpoint enable/address payload crosses
with a request/acknowledgement toggle. The retire interface feeds the
debugger's register snapshot and rolling trace.

```mermaid
flowchart LR
    HOST["External scan host"] -->|"TCK / TMS / TDI"| TAP["dsd8_debug_tap<br/>16 TAP states"]
    TAP -->|"TDO"| HOST
    TAP -->|"halt / run / step"| SYNC["2-flop single-bit synchronizers<br/>into CPU clock"]
    TAP <-->|"held enable/address + request/ack toggle"| BUNDLE["bundled-data CDC"]
    SYNC --> CPU["dsd8_cpu_impl"]
    BUNDLE --> CPU
    CPU -->|"halted, PC, IR, flags, reg data"| TAP
    CPU -->|"retire + writeback"| CAPTURE["Debug snapshot and<br/>8-entry trace buffer"]
    CAPTURE -->|"REG_READ / TRACE_READ data"| TAP
```

The 4-bit instruction register (IR) and 32-bit data registers shift
least-significant bit first.

| Debug IR | Name | Captured/scanned data |
|---:|---|---|
| `1` | IDCODE | `0x44534438` |
| `2` | CONTROL | Halt/run/step, breakpoint, register index, trace index |
| `3` | STATUS | Halted, flags, PC, current instruction |
| `4` | REG_READ | Zero-extended selected R0-R7 value |
| `5` | TRACE_READ | Selected 8-entry trace record |

CONTROL data-register layout:

| Bits | Meaning |
|---|---|
| `[1:0]` | `00` keep run control, `01` halt, `10` single-step, `11` run |
| `[2]` | Breakpoint enable |
| `[11:3]` | 9-bit absolute breakpoint address |
| `[14:12]` | Register index |
| `[17:15]` | Trace index; 0 selects newest |
| `[31:18]` | Reserved; write zero |

STATUS is `{2'b00, halted, flags[3:0], PC[8:0], IR[15:0]}`. Each trace record
contains `{3'b000, PC[8:0], IR[15:0], flags[3:0]}`. The eight-entry buffer
wraps; index zero addresses the newest entry.

```mermaid
sequenceDiagram
    participant Host as Scan host
    participant TAP as TAP (TCK)
    participant CPU as CPU clock domain
    Host->>TAP: TMS high for >= 5 TCK edges (reset TAP and controls)
    Host->>TAP: Shift instruction 2 into IR (CONTROL), LSB first
    Host->>TAP: Shift 32-bit CONTROL word, LSB first
    TAP->>CPU: Halt/run/step through 2-flop synchronizers
    TAP->>CPU: Held breakpoint bundle plus request toggle
    CPU-->>TAP: Breakpoint acknowledgement toggle
    CPU-->>TAP: Halted state, PC, IR, flags, register/trace values
    Host->>TAP: Select STATUS / REG_READ / TRACE_READ
    TAP-->>Host: Capture and shift out 32-bit data, LSB first
```

The interface is JTAG-style, not a complete IEEE 1149.1 implementation: it has
no boundary-scan chain, chain discovery, external TRST pin, or full external
debugger protocol. A five-TMS reset restores `IDCODE` and inactive TCK-domain
controls; `rst_n` is a separate reset sampled by the relevant clock domains.
Halt the CPU before taking a multi-register snapshot if coherent state is
required.

## 10. Assembly, simulation, and verification pipeline

`run_conformance.py` runs each `.asm` program end-to-end. For each program it
assembles a `.hex` image, creates a reference trace with the Python simulator,
compiles the RTL testbench with Icarus Verilog, runs `vvp`, and compares traces.

```mermaid
flowchart TD
    SOURCE["tests/conformance/*.asm"] --> ASM["tools/dsd8asm.py"]
    ASM --> IMAGE["build/conformance/*.hex"]
    IMAGE --> MODEL["tools/dsd8sim.py"]
    MODEL --> GOLD["*.gold.trace"]
    IMAGE --> IV["iverilog compiles RTL + tb_dsd8 + peripherals"]
    IV --> VVP["vvp runs RTL simulation"]
    VVP --> DUT["*.dut.trace"]
    GOLD --> CMP{"Exact line-by-line diff"}
    DUT --> CMP
    CMP -->|"same"| PASS["PASS"]
    CMP -->|"different"| FAIL["FAIL + first differing line"]
    VVP -. optional +VCD .-> WAVE["build/waveforms/*.vcd"]
```

The trace records sequence number, PC, instruction word, register write
enable/address/data, memory write enable/address/data, and `{Z,N,C,V}`. This
checks architectural behavior at retirement, rather than only checking a final
register value.

Unit tests are separate from conformance:

```mermaid
flowchart LR
    TBFILES["tb/tb_*.v<br/>except tb_dsd8.v"] --> COMPILE["Compile each against rtl/*.v"]
    COMPILE --> SIM["Run each with vvp"]
    SIM --> MARKER{"Exactly one valid marker<br/>and simulator status 0?"}
    MARKER -->|"one PASS"| UNITPASS["Unit test passes"]
    MARKER -->|"one FAIL"| UNITFAIL["Test failure"]
    MARKER -->|"missing/duplicate marker,<br/>compile or simulator error"| UNITERROR["Runner error"]
    DSD8TB["tb_dsd8.v"] --> CONF["run_conformance.py separately"]
```

The local conformance set has 12 programs: two worked examples and ten
directed cases for arithmetic edges, branches, shifts/CMP, memory, I/O,
handshake/stalls, flags, jumps, and logic. The repository documentation states
that these are a local regression set, not the separate official 40-program
course suite.

## 11. Project file map

```mermaid
flowchart TD
    ROOT["dsd8-SSJ project"]
    ROOT --> RTL["rtl/"]
    RTL --> CPU["dsd8_cpu.v<br/>core and debug controls"]
    RTL --> TOPS["dsd8_top.v<br/>dsd8_debug_top.v"]
    RTL --> DATAPATH["alu, flags_reg, register_file,<br/>data_memory, prog_counter"]
    RTL --> CONTROL["control_unit, instr_decoder,<br/>instr_memory, io_bus"]
    ROOT --> TOOLS["tools/"]
    TOOLS --> ASM["dsd8asm.py<br/>assembly to .hex"]
    TOOLS --> SIM["dsd8sim.py<br/>golden ISA model"]
    ROOT --> TB["tb/"]
    TB --> HARNESS["tb_dsd8.v<br/>retire-trace harness"]
    TB --> UNIT["module and debug unit benches"]
    ROOT --> TESTS["tests/conformance/*.asm"]
    ROOT --> SCRIPTS["scripts/"]
    SCRIPTS --> RUNNERS["run_unit_tests.py<br/>run_conformance.py"]
    SCRIPTS --> LINT["lint.sh"]
    ROOT --> PERIPH["sim/peripherals.v<br/>simulation-only reference models"]
    ROOT --> DOCS["docs/ and doc/"]
    DOCS --> GUIDES["spec companion docs,<br/>report templates, this guide"]
    ROOT --> BUILD["build/"]
    BUILD --> OUTPUTS["generated traces, simulator images,<br/>unit binaries, and VCD waveforms"]
```

Key RTL roles:

| File | Role |
|---|---|
| `rtl/dsd8_cpu.v` | Frozen CPU interface wrapper with debug controls tied inactive |
| `rtl/dsd8_cpu_impl.v` | CPU datapath/control implementation, debug capture, trace, and CDC bridge |
| `rtl/prog_counter.v` | 9-bit PC increment/load/hold |
| `rtl/instr_decoder.v` | Combinational instruction-field extraction |
| `rtl/instr_memory.v` | 512 x 16 program image loaded with `$readmemh` |
| `rtl/register_file.v` | Eight 8-bit registers, two combinational reads, one write |
| `rtl/alu.v` | Arithmetic, logical, shift, and compare operations |
| `rtl/flags_reg.v` | Architectural Z/N/C/V state |
| `rtl/data_memory.v` | 256 x 8 byte-addressed memory |
| `rtl/control_unit.v` | RUN / IO_WAIT / STOPPED sequencing and enables |
| `rtl/io_bus.v` | Board port decode and peripheral ready/data forwarding |
| `rtl/dsd8_top.v` | Normal board-facing integration |
| `rtl/dsd8_debug_top.v` | Board-facing integration with optional TAP |
| `rtl/dsd8_debug_tap.v` | TAP state machine, scan registers, debug commands |

## 12. Current boundaries and useful commands

- The PC is 9 bits, so it addresses 512 instruction words and wraps after
  `0x1FF`. Data memory is 256 bytes and uses 8-bit addresses.
- The architectural register file has eight 8-bit registers. Flags are
  `{Z,N,C,V}`.
- Ordinary instructions execute in RUN; I/O requests may consume additional
  cycles while `io_ready` is low.
- `sim/peripherals.v` is a behavioral verification model. The board top's
  peripheral pins are not wired to those reference models.
- Local test coverage passing does not establish full compliance with an
  official course conformance suite or physical FPGA timing/electrical
  behavior.
- The current command results and unresolved limitations are recorded in
  `docs/verification_audit_report.md`.

From the project root:

```text
make lint
make test
make conformance
make waveform
```

To select a conformance program and waveform filename:

```text
make waveform PROGRAM=case09_io_wait WAVEFORM=build/waveforms/io_wait.vcd
```

Open the resulting `.vcd` file in GTKWave. The current waveform from the
multiply example is `build/waveforms/sample01_multiply.vcd`.
