# DSD-8 Processor Project

This repository contains a working 8-bit DSD-8 microprocessor, its assembler and golden simulator, a trace-based conformance harness, and a lightweight JTAG-style debug interface.

The core implements the specified 16-bit ISA with an 8-bit datapath, 8 general-purpose registers, a 9-bit PC, 256-byte data memory, flags, and handshaked I/O.

## Project goal

The goal of this project is to design and verify a working DSD-8 CPU in Verilog.

The processor includes:
- register file
- arithmetic/logic unit (ALU)
- flags register
- control unit
- instruction memory
- data memory
- program counter
- I/O bus
- top-level integration module

The final result is checked using simulation and conformance tests, comparing the design against a golden reference implementation.

## Repository structure

```text
.
├── README.md                 # project overview and usage guide
├── Makefile                  # main certification commands
├── CONTRIBUTING.md           # contribution and workflow guidance
├── rtl/                      # processor implementation
│   ├── alu.v
│   ├── control_unit.v
│   ├── data_memory.v
│   ├── dsd8_cpu.v
│   ├── dsd8_top.v
│   ├── dsd8_debug_top.v
│   ├── dsd8_debug_tap.v
│   ├── flags_reg.v
│   ├── instr_decoder.v
│   ├── instr_memory.v
│   ├── io_bus.v
│   ├── prog_counter.v
│   └── register_file.v
├── tb/                       # testbench files
│   ├── README.md
│   ├── tb_dsd8.v
│   ├── tb_alu_example.v
│   └── tb_debug_tap.v
├── sim/                      # peripheral models for simulation
│   └── peripherals.v
├── tools/                    # assembler and reference simulator
│   ├── dsd8asm.py
│   └── dsd8sim.py
├── tests/
│   ├── conformance/
│   └── README.md
├── scripts/
│   ├── install_hooks.sh
│   ├── lint.sh
│   ├── run_conformance.py
│   └── run_unit_tests.py
├── doc/                      # design and verification templates
├── .github/                  # CI workflows and project automation
├── githooks/                 # repo hooks
└── .gitignore
```

## Main files to work with

### RTL design files
The most important files are inside `rtl/`:

- `rtl/dsd8_cpu.v`
  - Main processor core
  - Connects the fetch, decode, execute, and writeback stages

- `rtl/prog_counter.v`
  - Tracks the current instruction address

- `rtl/instr_memory.v`
  - Stores machine code instructions

- `rtl/instr_decoder.v`
  - Decodes the instruction word and generates control signals

- `rtl/register_file.v`
  - Stores general-purpose CPU registers

- `rtl/alu.v`
  - Performs arithmetic and logic operations

- `rtl/flags_reg.v`
  - Tracks condition flags such as zero, carry, negative, and overflow

- `rtl/data_memory.v`
  - Implements memory storage for data instructions

- `rtl/control_unit.v`
  - Coordinates the CPU state machine and control signals

- `rtl/io_bus.v`
  - Handles I/O accesses for ports and peripherals

- `rtl/dsd8_top.v`
  - Top-level system integration
- `rtl/dsd8_debug_top.v` and `rtl/dsd8_debug_tap.v`
  - Optional TAP-based halt, step, breakpoint, status, register, and trace access

### Verification and reference files
- `tools/dsd8asm.py`
  - Assembles `.asm` programs into machine code

- `tools/dsd8sim.py`
  - Golden simulator used as the reference model

- `tb/tb_dsd8.v`
  - Official conformance harness used by the grading flow

- `scripts/run_conformance.py`
  - Runs the conformance pipeline

- `scripts/run_unit_tests.py`
  - Runs the unit tests for each module

- `Makefile`
  - Central entry point for lint, test, and conformance

## How the project works

The repository uses a standard digital-design validation flow:

1. Write assembly code in `tests/conformance/`
2. Assemble it using `tools/dsd8asm.py`
3. Simulate the correct program behavior with `tools/dsd8sim.py`
4. Compile your hardware design with Icarus Verilog
5. Run the simulation of the RTL design
6. Compare the generated execution trace with the golden trace
7. Fix mismatches until the design is correct

The 12 programs in `tests/conformance/` cover the two reference examples and directed corner cases for ALU flags, all conditional branches, shifts, data memory, board and unmapped I/O, I/O stalls, jumps, and flag preservation. Use the same harness with another implementation by replacing the RTL sources in the compile command or working tree.

To run the same checks against a classmate's RTL directory without
replacing your own files:

```bash
python scripts/run_conformance.py --rtl-dir ../classmate/rtl
```

## Typical workflow

### 1. Start with the specification and files
Read:
- `README.md`
- `tools/dsd8asm.py`
- `rtl/dsd8_cpu.v`
- `tb/README.md`

### 2. Understand the instruction set
The assembler defines how instructions are encoded. This is essential because the CPU must match the ISA exactly.

### 3. Run the tests
The ALU unit test checks directed corner cases and 10,000 deterministic operand pairs per ALU opcode. The debug TAP/CPU tests exercise scans, stepping, breakpoints, and trace access; the I/O test checks that requests remain stable until ready.

### 4. Run lint
```bash
make lint
```

### 5. Run unit tests
```bash
make test
```

### 6. Run conformance tests
```bash
make conformance
```

### 7. Generate and view a waveform
```bash
make waveform
gtkwave build/waveforms/sample01_multiply.vcd
```

By default, the waveform target runs `sample01_multiply` and writes a VCD
file under `build/waveforms/`. Choose another conformance program and output
path with `make waveform PROGRAM=case03_arithmetic_edges WAVEFORM=build/waveforms/arithmetic.vcd`.
The VCD includes the testbench and complete CPU hierarchy.
If GTKWave initially shows only `X` values over a tiny time interval, choose
**Zoom → Zoom Full** to display the complete simulation. The processor remains
in reset for the first 35 ns, so values before then may be uninitialized.

## Design concept

This project is a small CPU architecture with:
- 8-bit register operations
- instruction memory fetch
- decoder-driven control
- ALU-based calculation
- branch and comparison support
- memory accesses
- I/O communication through ports

The processor behaves like a simple educational microcontroller-like CPU, and the project is intended to teach both hardware design and verification discipline.

## Why this repository matters

This project is not just about writing Verilog. It teaches a full engineering workflow:
- design the hardware
- define the ISA and its encoding
- implement the modules
- validate behavior with tests
- compare to a golden model
- pass CI and conformance checks

This is the same mindset used in real digital hardware development: specification, implementation, verification, and certification.

## Debug add-on

The optional `dsd8_debug_top` exposes TCK/TMS/TDI/TDO without changing the frozen `dsd8_cpu` or `dsd8_top` interfaces. It supports single-step, run/halt, one PC breakpoint, IDCODE, status, register reads, and an eight-entry retire trace. Protocol details and scan-register bit fields are in [docs/built_in_debugger_novelty.md](docs/built_in_debugger_novelty.md).

This makes the processor more practical for debugging and demonstration while still keeping the main architecture intact.

## Quick start

```bash
git clone <repo-url>
cd dsd8-SSJ
make lint
make test
make conformance
```

## Notes

The public CPU and board-top interfaces remain unchanged for compatibility with the supplied harness. Data memory is initialized to zero, I/O requests hold their address and data until `io_ready`, and the retire trace reports one record per completed instruction.

## Summary

This project is a small microprocessor design challenge built around:
- Verilog implementation
- assembler and simulator tools
- unit tests and conformance verification
- CI-style validation workflow
- CPU design and debugging practice

The main focus is not only writing HDL, but proving it works under a strict comparison-based verification process.

---

This repository is intended for learning, experimentation, and project-based digital system design work.
# DSD-8: 8-bit Harvard Microprocessor

**Digital System Design Project: Complete Documentation**

| | |
|---|---|
| **Project** | DSD-8, an 8-bit Harvard microprocessor with a built-in JTAG-style debugger |
| **Course** | Digital System Design |
| **University** | Sukkur IBA University |
| **Teacher and Supervisor** | Dr. Asim Samejo |
| **Documentation generated** | 3 December 2026, from the final project sources (`dsd8-SSJ`) and real simulation / synthesis runs |

## Team and Contributions

<table align="center">
  <tr>
    <td align="center" width="260">
      <img src="assets/sayed-ahmed-ali-shah.jpg" alt="Sayed Ahmed Ali Shah" width="200"><br>
      <b>Sayed Ahmed Ali Shah</b><br>133-23-0032<br>Datapath
    </td>
    <td align="center" width="260">
      <img src="assets/jai-kumar.jpg" alt="Jai Kumar" width="200"><br>
      <b>Jai Kumar</b><br>133-23-0027<br>Control and system integration
    </td>
    <td align="center" width="260">
      <img src="assets/sagar-ali.jpg" alt="Sagar Ali" width="200"><br>
      <b>Sagar Ali</b><br>133-23-0008<br>Debugger, tools and infrastructure
    </td>
  </tr>
</table>

### Sayed Ahmed Ali Shah (133-23-0032): Datapath

**RTL (5 files)**

- `rtl/alu.v`
- `rtl/register_file.v`
- `rtl/flags_reg.v`
- `rtl/prog_counter.v`
- `rtl/data_memory.v`

**Verification**

- `tb/tb_alu_example.v`
- `scripts/run_unit_tests.py`
- 4 conformance programs: ALU flags, arithmetic edges, shifts, data memory
- `doc/` (design and verification templates)

### Jai Kumar (133-23-0027): Control and system integration

**RTL (6 files)**

- `rtl/control_unit.v`
- `rtl/instr_decoder.v`
- `rtl/instr_memory.v`
- `rtl/dsd8_cpu.v`
- `rtl/io_bus.v`
- `rtl/dsd8_top.v`

**Verification**

- `tb/tb_dsd8.v`
- `tb/README.md`
- `sim/peripherals.v`
- 4 conformance programs: conditional branches, jumps, I/O and stalls, flag preservation
- `Makefile`

### Sagar Ali (133-23-0008): Debugger, tools and infrastructure

**RTL (2 files)**

- `rtl/dsd8_debug_top.v`
- `rtl/dsd8_debug_tap.v`

**Tools and verification**

- `tools/dsd8asm.py`
- `tools/dsd8sim.py`
- `tb/tb_debug_tap.v`
- `scripts/run_conformance.py`
- `scripts/lint.sh`
- `scripts/install_hooks.sh`
- 4 conformance programs: the two sample programs (e.g. `sample01_multiply`) and the unmapped I/O case
- `tests/README.md`

**Repo and docs**

- `README.md`
- `CONTRIBUTING.md`
- `.gitignore`
- `.github/` (CI workflows, CODEOWNERS, PR and issue templates)
- `githooks/`
- `docs/built_in_debugger_novelty.md`

## Contents

1. [Document 00 - Start Here: Index, Key Numbers, Warnings](#document-00---start-here-index-key-numbers-warnings)
2. [Document 01 - Architecture and Working of Every Part](#document-01---architecture-and-working-of-every-part)
3. [Document 02 - Instruction Set and Instruction Diagrams](#document-02---instruction-set-and-instruction-diagrams)
4. [Document 03 - Timing Diagrams](#document-03---timing-diagrams)
5. [Document 04 - Module-by-Module Response](#document-04---module-by-module-response)
6. [Document 05 - Workflow and Implementation Chart](#document-05---workflow-and-implementation-chart)
7. [Document 06 - The Add-On: Built-in Debugger (JTAG TAP)](#document-06---the-add-on-built-in-debugger-jtag-tap)
8. [Document 07 - Control Signals and Commands](#document-07---control-signals-and-commands)
9. [Document 08 - Testbenches and Test-Bench Performance](#document-08---testbenches-and-test-bench-performance)
10. [Document 09 - Bugs, Debugging Method and Findings](#document-09---bugs-debugging-method-and-findings)
11. [Document 10 - Gate-Level Implementation](#document-10---gate-level-implementation)
12. [Document 11 - How the Hardware Recognizes Things](#document-11---how-the-hardware-recognizes-things)

---

## Document 00 - Start Here: Index, Key Numbers, Warnings

Where every requested item is, how the results were produced, what to fix before submission

### 1. What you received

Your request, item by item, and where each answer is. Every document is a stand-alone PDF; a combined PDF with everything is also provided.

|**You asked for**|**Where it is**|
|---|---|
|**Timing diagram**|Document 03 – 12 real waveforms (reset, instructions,<br>loop/branch, ALU+flags, store/load, I/O, SLOW_ECHO stall,<br>HLT, debugger halt/step/breakpoint, TAP scans), cycle<br>counts and CPI of all 12 programs|
|**Instruction diagram**|Document 02 – instruction formats, opcode map, one<br>data-path diagram per instruction class, assembler,<br>worked example|
|**Define the working of each part**|Document 01 §4 – purpose, ports, internal working,<br>behaviour of every module; Document 11 – how each<br>thing is recognised|
|**Full workflow**|Document 05 §1, §3–§5 – development flow, toolchain<br>flow, instruction-cycle flow, debug-session flow, CI flow|
|**Project implementation "giant chart"**|Document 05 §2 – one-page chart (also delivered as a<br>PNG)|
|**Core diagram of the architecture**|Document 01 §2 – block diagram, hierarchy and system<br>diagrams|
|**Show and explain module response, module by**<br>**module**|Document 04 – stimulus/response tables for every<br>module, from real simulation|
|**Add-on details**|Document 06|
|**Required modules for the add-on**|Document 06 §2|
|**What are control commands**|Document 07 – hardware control signals, control matrix,<br>FSM, equations, debugger commands, device commands|
|**What the bugs were and how we worked on them**|Document 09 –**read §1 first**(your repo has no real bug<br>record; I did not invent one)|
|**Test bench and its performance**|Document 08|
|**Gate-level implementation**|Document 10 – real Yosys netlists, gate counts,<br>schematics, gate-level simulation|
|**How the hardware recognises things**|Document 11|

### 2. Everything in one table – the project's key numbers

|**Item**|**Value**|
|---|---|
|Architecture|8-bit Harvard, 16-bit instructions, single-cycle (IN/OUT<br>multi-cycle), hard-wired control|
|Instructions|16 opcodes (NOP, LDI, LD, ST, ADD, SUB, AND, OR, XOR,<br>SHL, SHR, CMP, JMP, Bcc ×8, IN/OUT, HLT)|
|Registers / flags|R0–R7 (8 bit), flags Z N C V|
|Memories|instruction ROM 512 × 16, data RAM 256 × 8|
|Timing|1 cycle per ordinary instruction; IN/OUT ≥ 2; SLOW_ECHO<br>3 + (0..7)|
|Size (Yosys)|whole CPU incl. RAM 7,850 cells / 2,128 flip-flops; logic<br>without RAM ≈ 717 cells; debug add-on ≈ +1,350 cells|
|Critical path|28 gate levels|
|Verification|lint clean; 4/4 unit tests; 12/12 conformance (Icarus**and**<br>Verilator); 12/12 gate-level netlist; ALU 80,028 checks;<br>control unit 16,512/16,512 equation checks|
|Test-suite quality|mutation score 26/28 (92.9 %), 28/28 with the two extra<br>tests; coverage 93.9 % (Verilator line + toggle)|
|Add-on|JTAG-style debug TAP: halt, run, single-step, 1 breakpoint,<br>register read, STATUS, 8-entry trace|

### 3. How this was produced (so you know how far to trust it)

Everything numeric in these documents comes from **running your project** :

- your RTL was simulated with Icarus Verilog (and Verilator for a second opinion) – all waveforms are drawn from the resulting VCD files;

- the gate level comes from **Yosys** synthesis of your RTL, and the netlist was simulated with your 12 programs;

- module responses come from small characterisation testbenches (delivered in the ZIP);

- statements about code were checked against the source files; where my first reading of a result was wrong (for example a debug session that stalled because my own testbench did not pulse TCK during reset, a wrong JMP cycle number in a caption, a trace file that a mutation run had overwritten, an "80k checks" figure that I replaced by the exact count 80,028) I re-checked it and corrected it before putting it in the documents.

What is **not** measured: clock frequency (depends on the target technology), power, and anything about the official hidden test suite of the course.

### 4. Things you must know before you present or submit

**1. The finished design is not on** **`main` .** `main` and GitHub ( `origin/main` ) still point to the 27 October commit (stubs + proposal). The implementation, the debugger, the extra tests exist only as 21 modified + 17 untracked files in your working folder (plus local checkpoint snapshots). Commit, push and tag it. (Document 05 §6, Document 09 F9.)

**2. The bug log is empty.** The repository has the blank template only. Document 09 gives a method, 28 reproducible bug examples and filled rows for the findings of this analysis, but **only you know the bugs you really fixed** . Tell me and I will add them – do not present the injected bugs as your history.

**3. Two real test gaps were found and closed with extra files** ( `extras/` ) : `case13_high_jump.asm` and `tb_io_protocol.v` . They are not in your repository yet.

**4. The add-on is a debugger.** My notes from earlier sessions mentioned other add-on ideas (variable-latency FSM, a master testbench). The repository you uploaded implements and documents the **JTAG-style debugger** ; I documented what is in the files. If your instructor expects a different novelty, tell me.

### 5. Findings at a glance (details in Document 09)

|**ID**|**Finding**|
|---|---|
|F1|Conformance traces have no timing → I/O handshake<br>bugs invisible (closed by<br>`tb_io_protocol.v`)|
|F2|No program uses addresses ≥ 0x100 → 9-bit jump<br>truncation invisible (closed by<br>`case13_high_jump.asm`)|
|F3|`tb_debug_cpu` is simulator-order dependent (reset-<br>release race): passes in Icarus, fails in Verilator|
|F4|TAP registers need TCK pulses during reset (X otherwise,<br>in simulation)|
|F5|A second RUN does not resume from a breakpoint – use<br>STEP then RUN|
|F6|Data-memory zeroing is an<br>`initial` value, lost in a cell<br>netlist without init|
|F7–F8|Multi-bit CDC without handshake; unknown IR is not a 1-<br>bit BYPASS|
|F9|Design not committed on<br>`main`|
|F10|README mentions files that are not in the ZIP; tb list<br>outdated|

### 6. Suggested reading order for an oral defence

1. Document 01 §1–§3 (what the machine is) → 2. Document 02 §1–§2 (instructions) → 3. Document 03 T1, T5, T6 (timing) → 4. Document 07 §3–§4 (control) → 5. Document 06 (add-on) → 6. Document 08 §5 and Document 09 §3 (how you know it works) → 7. Document 10 §2–§3 (what it is made of).

### 7. Contents of the ZIP

|**Folder**|**Content**|
|---|---|
|`pdf/`|the 12 PDFs and the combined PDF|
|`figures/`|every diagram and waveform as PNG (and<br>`.dot` sources)|
|`gate_level/`|Yosys scripts, gate-level netlists (whole CPU and per<br>module), statistics, gate-simulation script|
|`simulation/`|characterisation testbenches and their outputs, debug-<br>session testbench/log/VCD, conformance VCDs|
|`verification/`|mutation study(<br>`mutants.py`,runner, results), coverage<br>numbers|
|`extras/`|`case13_high_jump.asm`,<br>`tb_io_protocol.v`|
|`scripts/`|the generators used for the figures and documents|

## Document 01 - Architecture and Working of Every Part

Core architecture diagram, module hierarchy, definition and working of each module

### 1. The DSD-8 at a glance

**DSD-8** is an 8-bit processor with a **Harvard architecture** (instructions and data live in two separate memories), **16-bit fixed-length instructions** , a **hard-wired control unit** (no microcode) and a **single-cycle datapath** : an ordinary instruction is fetched, decoded, executed and written back inside _one_ clock cycle. Only the two I/O instructions ( `IN` , `OUT` ) can take more than one cycle, because they must wait for a device to say "ready".

|**Item**|**Value in this design**|**Where it is implemented**|
|---|---|---|
|Data width|8 bits|every datapath bus|
|Instruction width|16 bits (fixed)|`instr_memory`,<br>`instr_decoder`|
|General registers|8 registers<br>`R0..R7`,8 bits each, all<br>general-purpose (R0 is**not**hard-<br>wired to zero)|`register_file`|
|Program counter|9 bits, so 512 instruction words<br>(addresses 0x000–0x1FF)|`prog_counter`|
|Instruction memory|512 × 16 ROM, loaded from a<br>`.hex`<br>file at simulation start|`instr_memory`|
|Data memory|256 × 8 RAM, register-indirect<br>addressing only, initialised to 0x00|`data_memory`|
|Status flags|Z (zero), N (negative), C (carry / no-<br>borrow), V (signed overflow)|`alu` computes,<br>`flags_reg` stores|
|Instructions|16 opcodes: NOP, LDI, LD, ST, ADD,<br>SUB, AND, OR, XOR, SHL, SHR, CMP,<br>JMP, Bcc (8 conditions), IN/OUT, HLT|`control_unit`|
|I/O space|256 ports (8-bit port number inside<br>the instruction)|`io_bus` (+ simulation peripherals)|
|Clock / reset|one clock, rising-edge;<br>**synchronous, active-low**<br>`rst_n`|all modules|
|Timing|ordinary instruction = 1 cycle; IN/<br>OUT = at least 2 cycles; SLOW_ECHO<br>= 3 + (0..7) cycles|`control_unit` FSM|
|Add-on|JTAG-style debug port: halt, run,<br>single-step, breakpoint, register read,<br>8-entry retire trace|`dsd8_debug_tap` + debug logic in<br>`dsd8_cpu_impl`|

##### 1.1 The I/O port map

The `IN` / `OUT` instruction carries an 8-bit port number. Ports below 0x20 are decoded inside `io_bus` ; ports 0x20 and above are forwarded to the peripheral models in `sim/peripherals.v` .

|**Port**|**Name**|**Direction**|**Behaviour (as**<br>**implemented)**|
|---|---|---|---|
|0x00|SWITCHES|read|returns the 8 board<br>switches; never stalls|
|0x01|BUTTONS|read|returns<br>`{000,`<br>`buttons[4:0]}`;never stalls|
|0x02|LEDS|write|8-bit LED register, written<br>at the clock edge when the<br>instruction completes|
|0x10|SEG_VALUE|write|value shown on the seven-<br>segment display (low<br>nibble is decoded)|
|0x11|SEG_ENABLE|write|which display digits are on<br>(<br>`an = ~seg_enable[3:0]`)|
|0x20|UART_TX|write|accepted immediately<br>(model)|
|0x21|UART_RX|read|always 0x00 (model never<br>has a byte waiting)|
|0x22|UART_STATUS|read|always 0x00|
|0x30|TIMER_COUNT|read|free-running 8-bit counter<br>value|
|0x31|TIMER_CTRL|write|bit0 = enable, bit1 = clear<br>count|
|0x40|SLOW_ECHO|read / write|stores the written byte,<br>returns it on read; holds<br>`io_ready` low for 0–7 extra<br>cycles|
|any other|unmapped|read / write|read returns 0x00, write is<br>discarded,**never stalls**|

On the two board tops ( `dsd8_top` , `dsd8_debug_top` ) the peripheral side is tied off ( `periph_ready = 1` , `periph_rdata = 0` ) , so ports 0x20+ return 0 and never stall. The UART, timer and SLOW_ECHO behaviour exists only in simulation.

### 2. Core architecture diagram

The next page is the main architecture diagram. Read it as three kinds of wire:

- **blue = data** (instruction word, register values, ALU result, memory data);

- **blue = data** (instruction word, register values, ALU result, memory data);

- • **green = addresses and register selects** (PC → ROM address, `rs1` / `rs2` / `rd` fields, memory address, port number);

- **red dashed = control** (every enable/select produced by the control unit, plus the `io_ready` handshake coming back).

![Figure 2.1](assets/fig-p0011-00.png)

_Figure 2.1 – Core architecture of_ _`dsd8_cpu` (hand-laid block diagram). The decoder is only wires; the control unit is the only block that "decides" anything._

##### 2.1 How to read the diagram in one paragraph

The **PC** addresses the **instruction ROM** ; the 16-bit word goes to the **decoder** , which simply cuts the word into fields. The _opcode_ (and, for branches, the _cond_ field) goes to the **control unit** ; `rs1` and either `rs2` or `rd` (through the small **ra2 mux** ) address the **register file** , which immediately (combinationally) presents two operands `rd1` and `rd2` . The **ALU** works on those two operands and produces a result plus four flag bits. Depending on the instruction, the value written back into the register file comes through the **write-back mux** from the ALU, from **data memory** , from the **immediate** in the instruction, or from the **I/O bus** . `rd1` is also the _address_ of data memory and `rd2` is its _store data_ and the _OUT data_ . At the clock edge the control unit's enables decide what actually changes: the register file ( `rf_we` ) , data memory ( `mem_we` ) , the flags ( `flags_we` ) and the PC ( `pc_en` , `pc_load` ) .

![Figure 2.2](assets/fig-p0013-00.png)

_Figure 2.2 – The same architecture generated automatically from the connection list (graphviz). It is the base picture used for the per-instruction path diagrams in Document 02._

![Figure 2.3](assets/fig-p0014-00.png)

_Figure 2.3 – Module hierarchy: who instantiates whom._ _`dsd8_cpu` is a thin frozen-interface wrapper around_ _`dsd8_cpu_impl` ; the debugger needs extra ports, so the debug top instantiates_ _`dsd8_cpu_impl` directly._ _`dsd8_ref_peripherals` is simulation-only._

![Figure 2.4](assets/fig-p0015-00.png)

_Figure 2.4 – System-level view of_ _`dsd8_debug_top` : CPU, instruction ROM, I/O bus with the board devices, and the debug TAP connected to an external scan host through TCK/TMS/TDI/TDO._ _`dsd8_top` is the same system without the TAP._

#### 3. One clock cycle of one instruction

![Figure 3.1](assets/fig-p0016-01.png)

_Figure 3.1 – What happens for every instruction. Fetch → decode → register read → execute are combinational and finish within the same RUN cycle; the_ results* are committed at the next rising clock edge. Only opcode 0xE (IN/OUT) detours through IO_WAIT.*

Because everything before the clock edge is purely combinational logic, the **clock period must be long enough for the slowest path** : PC register → ROM → decoder → register file read → ALU (or datamemory read) → write-back mux → register-file D input. Yosys measured this path as **28 gate levels** in the synthesised CPU (see Document 10).

### 4. Definition and working of every part

Each module below is described the same way: **purpose → ports → how it works → behaviour summary → what it must NOT do** . Owners (members A, B, C) are the ones named in the file headers. The measured responses of every module (real simulation output) are in Document 04, and the gatelevel realisation is in Document 10.

##### 4.1 `instr_memory` (owner A) – instruction ROM

|**Port**|**Dir**|**Width**|**Meaning**|
|---|---|---|---|
|`clk`|in|1|unused (the read is<br>combinational); kept for a<br>uniform interface|
|`addr`|in|9|word address = PC|
|`data`|out|16|the instruction word at<br>`addr`|

**How it works.** A 512 × 16 array. At simulation start an `initial` block reads the file named by the parameter `IMAGE` (default `program.hex` ) with `$readmemh` ; the simulator command line can override the file with `+IMAGE=<file>` . The output is `assign data = mem[addr];` , i.e. a _combinational_ read: the instruction for the current PC is available as soon as the PC changes, with no clock needed. Locations that the `.hex` file does not cover stay unknown ( `X` ) in simulation. It is a ROM for the processor: nothing in the CPU can write to it.

##### 4.2 `prog_counter` (owner A) – program counter

|**Port**|**Dir**|**Width**|**Meaning**|
|---|---|---|---|
|`clk`,<br>`rst_n`|in|1|clock, synchronous active-<br>low reset|
|`pc_en`|in|1|1 = the PC may change<br>this cycle|
|`pc_load`|in|1|1 = load<br>`branch_addr`,0 =<br>increment|
|`branch_addr`|in|9|jump target(<br>`addr9` field of<br>the instruction)|
|`pc`|out|9|current program counter<br>(drives<br>`imem_addr`)|

**How it works.** A 9-bit register updated on the rising edge:

-

   - `rst_n = 0` → `pc <= 0` ;

- else if `pc_en = 0` → hold (this is how IN/OUT waits, HLT and the debugger freeze the program);

- else if `pc_load = 1` → `pc <= branch_addr` ;

• else → `pc <= pc + 1` (wraps from 0x1FF to 0x000, verified in Document 04).

Branch targets are **absolute 9-bit addresses** , not offsets.

##### 4.3 `instr_decoder` (owner A) – field extractor

Pure wiring (Yosys reports **0 gates** ). It cuts the 16-bit instruction into every field the rest of the CPU might need, always from the same bit positions:

|**Output**|**Bits**|**Used by**|
|---|---|---|
|`opcode`|[15:12]|control unit, ALU(<br>`op`),<br>`ra2` mux|
|`rd`|[11:9]|register-file write address; also the<br>_source_register for<br>`ST` and<br>`OUT`|
|`cond`|[11:9]|branch condition (same bits as<br>`rd`;<br>only meaningful for opcode 0xD)|
|`rs1`|[8:6]|register-file read address 1|
|`rs2`|[5:3]|register-file read address 2|
|`imm8`|[7:0]|immediate for<br>`LDI`|
|`port`|[7:0]|port number for<br>`IN`/<br>`OUT` (same bits<br>as<br>`imm8`)|
|`addr9`|[8:0]|jump/branch target|
|`io_dir`|[8]|0 =<br>`IN`,1 =<br>`OUT`|

Which fields _matter_ is decided by the opcode, not by the decoder. This is why the decoder has no logic at all.

##### 4.4 `register_file` (owner B) – eight 8-bit registers

|**Port**|**Dir**|**Width**|**Meaning**|
|---|---|---|---|
|`clk`,<br>`rst_n`|in|1|clock, synchronous reset to<br>0x00|
|`ra1`,<br>`ra2`|in|3|read addresses|
|`rd1`,<br>`rd2`|out|8|read data (combinational)|
|`we`,<br>`wa`,<br>`wd`|in|1, 3, 8|write enable, write<br>address, write data|

**How it works.** Two _asynchronous_ (combinational) read ports and one _synchronous_ write port. `rd1 = regs[ra1]` , `rd2 = regs[ra2]` ; on the rising edge, if `we = 1` , `regs[wa] <= wd` . Consequence verified in simulation: reading and writing the **same** register in the same cycle returns the **old** value during that cycle, and the new value only after the clock edge. This is what lets `ADD R3, R3, R1` work in a single cycle (the register is read, the sum is computed, and the sum is stored at the edge). Reset clears all eight registers.

##### 4.5 `alu` (owner B) – arithmetic/logic unit

|**Port**|**Dir**|**Width**|**Meaning**|
|---|---|---|---|
|`a`,<br>`b`|in|8|operands (from<br>`rd1`,<br>`rd2`)|
|`op`|in|4|the instruction opcode<br>itself (no separate ALU<br>code)|
|`result`|out|8|result|
|`flag_z/n/c/v`|out|1 each|zero, negative, carry,<br>overflow of_this_operation|

Purely combinational. Behaviour by opcode:

|**`op`**|**Instruction**|**`result`**|**C**|**V**|
|---|---|---|---|---|
|0x4|ADD|`a + b`|carry out of bit 7|`(a7 == b7) & (r7 !=`<br>`a7)`|
|0x5|SUB|`a + ~b + 1`|1 =**no borrow**<br>(carry out)|`(a7 != b7) & (r7 !=`<br>`a7)`|
|0xB|CMP|same as SUB (result<br>not stored)|same as SUB|same as SUB|
|0x6|AND|`a & b`|0|0|
|0x7|OR|`a \| b`|0|0|
|0x8|XOR|`a ^ b`|0|0|
|0x9|SHL|`{a[6:0], 0}`|`a[7]` (bit shifted out)|0|
|0xA|SHR|`{0, a[7:1]}` (logical)|`a[0]`|0|
|others|–|0x00|0|0|

Z = ( `result == 0` ) , N = `result[7]` for every operation. SHL/SHR shift **by one bit** ; the shifted operand is `rd1` (= `rs1` ) , `rs2` is ignored.

##### 4.6 `flags_reg` (owner B) – flag register

A 4-bit register `{Z, N, C, V}` . On the rising edge: reset → `0000` ; else if `flags_we = 1` → load the ALU flags; otherwise **hold** . The control unit raises `flags_we` only for the eight flag-setting instructions (ADD, SUB, AND, OR, XOR, SHL, SHR, CMP). `LDI` , `LD` , `ST` , `IN` , `OUT` and branches never change the flags (tested by `case11_flags_preserved` ) .

##### 4.7 `data_memory` (owner C) – 256-byte RAM

|**Port**|**Dir**|**Width**|**Meaning**|
|---|---|---|---|
|`clk`|in|1|write clock|
|`addr`|in|8|byte address (=<br>`rd1`)|
|`we`|in|1|write enable (=<br>`mem_we`)|
|`wdata`|in|8|store data (=<br>`rd2`)|
|`rdata`|out|8|read data,**combinational**|

`rdata = mem[addr]` always; on the rising edge, if `we` , `mem[addr] <= wdata` . All 256 bytes are set to 0x00 by an `initial` block, so a never-written location reads as zero (required by `case07_zero_memory` ) . The 8-bit address is exactly the width of a register, which is why addressing is _register-indirect only_ .

**Design note (found during gate-level work).** The zero-initialisation is an `initial` value, not a reset action. It is correct in simulation and on an FPGA (flip-flop initial values are part of the bitstream) but it is lost if a synthesis flow strips initial values (see Document 10, section 10.6).

##### 4.8 `control_unit` (owner C) – the FSM and all enables

|**Port**|**Dir**|**Width**|**Meaning**|
|---|---|---|---|
|`clk`,<br>`rst_n`|in|1|clock, reset|
|`opcode`|in|4|instruction opcode (forced<br>to 0 by the CPU when<br>stopped)|
|`cond`|in|3|branch condition|
|`flags`|in|4|`{Z,N,C,V}` from<br>`flags_reg`|
|`io_ready`|in|1|device is ready (gated by<br>`execution_enable`)|
|`pc_en`,<br>`pc_load`|out|1|PC control|
|`rf_we`|out|1|register-file write enable|
|`mem_we`|out|1|data-memory write enable|
|`io_rd`,<br>`io_wr`|out|1|I/O request (both asserted<br>in IO_WAIT; the CPU masks<br>one using<br>`io_dir`)|
|`flags_we`|out|1|flag-register write enable|
|`wb_sel`|out|2|write-back mux select|
|`halted`|out|1|1 while in STOPPED|
|`retire`|out|1|pulses once when an<br>instruction completes|

**How it works.** A three-state FSM (see the state diagram in Document 07, Figure 7.1): **RUN** , **IO_WAIT** , **STOPPED** . In RUN, the opcode alone selects every output through a combinational decode (the full table, which was verified exhaustively against the RTL, is in Document 07). In IO_WAIT the CPU holds its I/O request and waits for `io_ready` ; when it arrives, the instruction retires, the PC advances and (for `IN` ) the register file is written with `wb_sel = 11` . STOPPED is absorbing until reset.

##### 4.9 `io_bus` (owner C) – port decode and handshake

- decodes `io_port` : 0x00 switches, 0x01 buttons, 0x02 LEDs, 0x10/0x11 seven-segment, ≥ 0x20 forwarded to peripherals;

- **read data** : `io_rdata = switches / {000,buttons} / periph_rdata / 0x00` depending on the port;

- **handshake** : `io_ready = !request || !peripheral_port || periph_ready` – i.e. board ports and "no request" are always ready; only peripheral ports can hold the CPU;

- **board registers** : on a write that is ready ( `io_wr && io_ready` ) , the LED / seven-segment registers are loaded on the clock edge.

##### 4.10 `dsd8_ref_peripherals` (given, simulation only)

UART_TX/RX/STATUS models, a timer (port 0x30/0x31) and SLOW_ECHO (port 0x40). SLOW_ECHO samples a free-running 3-bit counter when a request starts and holds `periph_ready` low until that many extra cycles have counted down. It exists so that "a fault in a peripheral cannot masquerade as a fault in the processor".

##### 4.11 `dsd8_cpu_impl` / `dsd8_cpu` – the glue that makes it a CPU

`dsd8_cpu_impl` contains everything in Figure 2.1 that is not a separate module:

- the **`ra2` mux** : `ra2 = (opcode == ST or IN/OUT) ? rd : rs2` – stores and outputs read their _source_ from the `rd` field;

- the **write-back mux** : `rf_wdata = {ALU, data memory, imm8, io_rdata}[wb_sel]` ;

-

- **I/O direction gating** : `io_rd = cu_io_rd & !io_dir` , `io_wr = cu_io_wr & io_dir` ; and `rf_we` is suppressed for `OUT` ;

- the **retire interface** ( `retire` , `retire_pc` , `retire_ir` , `retire_rf_*` , `retire_mem_*` , `retire_flags` ) that the harness records into a trace;

- the **debug logic** (synchronisers, halt/step/run/breakpoint state machine, shadow registers, 8-entry trace buffer) described in Document 06;

- `execution_enable = rst_n & !debug_stopped & !breakpoint_hit` , which gates `pc_en` , `rf_we` , `mem_we` , I/O and `retire` so that a stopped CPU is truly frozen.

`dsd8_cpu` is the **frozen interface** that the course harness binds to by name. It simply instantiates `dsd8_cpu_impl` with all debug inputs tied to 0 and the debug outputs unused, so when synthesised **all debug logic disappears** (Yosys: 7,850 cells instead of 8,846).

##### 4.12 `dsd8_top` and `dsd8_debug_top`

Board-level wrappers. Both contain `instr_memory` , the CPU, `io_bus` and a seven-segment decoder ( `seg` is the standard 7-segment pattern for the low nibble of `seg_value` , `an = ~seg_enable[3:0]` ). `dsd8_debug_top` additionally contains `dsd8_debug_tap` and uses `dsd8_cpu_impl` directly. The `halted` output pin is high when the CPU is stopped by HLT **or** by the debugger.

##### 4.13 `tb_dsd8` – the conformance harness (given)

Instantiates `dsd8_cpu` , `instr_memory` , `io_bus` and `dsd8_ref_peripherals` , releases reset after 4 clock edges, and on every cycle where `retire = 1` writes one line to a trace file: sequence number, PC, instruction, register write, memory write and flags. It stops when `halted` is seen (or at `MAX_CYCLES = 200000` ) and can dump a VCD with `+VCD=<file>` . Document 08 explains the comparison against the golden Python model.

### 5. The retire interface (what the harness sees)

|**Signal**|**Meaning**|
|---|---|
|`retire`|1 for exactly one cycle per completed instruction|
|`retire_pc`,<br>`retire_ir`|address and word of that instruction|
|`retire_rf_we`,<br>`retire_rf_addr`,<br>`retire_rf_data`|register write (address and data are forced to 0 when no<br>write)|
|`retire_mem_we`,<br>`retire_mem_addr`,<br>`retire_mem_data`|data-memory write (zeros when no write)|
|`retire_flags`|flag value_after_the instruction (new ALU flags if<br>`flags_we`,otherwise the unchanged flags)|

Note that I/O write **data** and the I/O handshake timing are _not_ part of this trace – a fact that matters for test coverage (Document 09, findings F1 and F2).

### 6. Reset behaviour

|**State element**|**Value after reset**|**Mechanism**|
|---|---|---|
|PC|0x000|`prog_counter`,synchronous|
|R0–R7|0x00|`register_file`,synchronous|
|Flags|0000|`flags_reg`,synchronous|
|Control FSM|RUN|`control_unit`,synchronous|
|LED / seven-segment registers|0x00|`io_bus`,synchronous|
|Data memory|0x00|initial value (not a reset action)|
|Debug synchronisers,<br>`debug_stopped`,step/skip flags,<br>shadow registers, trace buffer|0|`dsd8_cpu_impl`,synchronous|
|TAP state, IR, request registers|TEST_LOGIC_RESET, IDCODE, 0|`dsd8_debug_tap`, **synchronous to**<br>**TCK**|

While `rst_n = 0` nothing executes: `execution_enable = 0` gates every write and the retire pulse.

### 7. Source files and sizes

|**File**|**Lines**|**Role**|
|---|---|---|
|`rtl/alu.v`|77|ALU|
|`rtl/control_unit.v`|125|FSM and enables|
|`rtl/data_memory.v`|44|data RAM|
|`rtl/dsd8_cpu.v`|370|core + wrapper + debug logic|
|`rtl/dsd8_debug_tap.v`|140|JTAG-style TAP|
|`rtl/dsd8_debug_top.v`|182|board top with debugger|
|`rtl/dsd8_top.v`|130|board top|
|`rtl/flags_reg.v`|27|flag register|
|`rtl/instr_decoder.v`|36|field extractor|
|`rtl/instr_memory.v`|33|ROM|
|`rtl/io_bus.v`|76|port decode|
|`rtl/prog_counter.v`|31|PC|
|`rtl/register_file.v`|42|register file|
|`sim/peripherals.v`|99|simulation peripherals|
|`tb/` (5 files)|850|testbenches|
|`tools/dsd8asm.py`,<br>`tools/`|302 + 318|assembler, golden simulator|
|`dsd8sim.py`|||

## Document 02 - Instruction Set and Instruction Diagrams

Formats, opcode map, per-instruction data paths, assembler, worked example

### 1. Instruction formats

Every DSD-8 instruction is one 16-bit word. The **top four bits are always the opcode** . The remaining 12 bits are used differently by each format, but the _decoder always slices the same fixed bit positions_ (see Document 01, §4.3); the opcode decides which slices matter.

![Figure 1.1](assets/fig-p0027-00.png)

_Figure 1.1 – The ten instruction formats with a real encoded example for each (all examples were produced by_ _`tools/dsd8asm.py` ) . Grey = unused bits, always 0_

_when assembled._

##### 1.1 Bit-level walk-through of three encodings

|**Assembly**|**Hex**|**Bits 15..0**|**How to read it**|
|---|---|---|---|
|`ADD R3, R1, R2`|`0x4650`|`0100 011 001 010 000`|opcode 4 = ADD;**rd**= 011<br>= R3;**rs1**= 001 = R1;**rs2**<br>= 010 = R2; low 3 bits<br>unused|
|`LDI R1, 13`|`0x120D`|`0001 001 0 0000 1101`|opcode 1 = LDI;**rd**= 001<br>= R1; bit 8 = 0;**imm8**=<br>0x0D = 13|
|`OUT 0x40, R1`|`0xE340`|`1110 001 1 0100 0000`|opcode E = I/O; field [11:9]<br>= 001 =**source register**<br>**R1**;**bit 8 = 1 → OUT**(0<br>would be IN);**port**= 0x40|

##### 1.2 The opcode map

|**Opcode**|**Mnemonic**|**Format**|**Operation**|**Flags set?**|**Cycles**|
|---|---|---|---|---|---|
|0x0|`NOP`|none|nothing|no|1|
|0x1|`LDI rd, imm8`|I|`rd ← imm8`|no|1|
|0x2|`LD rd, [rs1]`|M|`rd ← DMEM[rs1]`|no|1|
|0x3|`ST [rs1], rs2`|M|`DMEM[rs1] ← rs2`|no|1|
|0x4|`ADD rd, rs1,`<br>`rs2`|R3|`rd ← rs1 + rs2`|Z N C V|1|
|0x5|`SUB rd, rs1,`<br>`rs2`|R3|`rd ← rs1 − rs2`|Z N C V|1|
|0x6|`AND rd, rs1,`<br>`rs2`|R3|`rd ← rs1 & rs2`|Z N (C=0, V=0)|1|
|0x7|`OR rd, rs1, rs2`|R3|`rd ← rs1 \| rs2`|Z N (C=0, V=0)|1|
|0x8|`XOR rd, rs1,`<br>`rs2`|R3|`rd ← rs1 ^ rs2`|Z N (C=0, V=0)|1|
|0x9|`SHL rd, rs1`|R2|`rd ← rs1 << 1`,<br>C ← old bit 7|Z N C (V=0)|1|
|0xA|`SHR rd, rs1`|R2|`rd ← rs1 >> 1`<br>(logical), C ← old<br>bit 0|Z N C (V=0)|1|
|0xB|`CMP rs1, rs2`|R2|flags ← flags of<br>`rs1 − rs2`; **no**<br>**register**<br>**written**|Z N C V|1|
|0xC|`JMP addr9`|J|`PC ← addr9`|no|1|
|0xD|`Bcc addr9`|B|`if cond then PC`<br>`← addr9 else PC`<br>`← PC+1`|no (reads flags)|1|
|0xE|`IN rd, port`|P|`rd ← IO[port]`|no|≥ 2|
|0xE|`OUT port, rs`|P|`IO[port] ← rs`|no|≥ 2|
|0xF|`HLT`|none|stop (FSM →<br>STOPPED)|no|1, then halted|

**Branch conditions** ( `cond` = bits [11:9]):

|**cond**|**Mnemonic**|**Taken when**|**Flag test**|
|---|---|---|---|
|000|`BEQ`|equal / zero|Z = 1|
|001|`BNE`|not equal|Z = 0|
|010|`BCS`|carry set (for SUB/CMP:_no_<br>_borrow_, i.e.<br>`rs1 ≥ rs2`<br>unsigned)|C = 1|
|011|`BCC`|carry clear (borrow,<br>`rs1 <`<br>`rs2` unsigned)|C = 0|
|100|`BMI`|negative|N = 1|
|101|`BPL`|positive or zero|N = 0|
|110|`BVS`|signed overflow|V = 1|
|111|`BVC`|no overflow|V = 0|

There is **no "subtract immediate"** , no "move" and no "not". The assembler provides two _pseudoinstructions_ : `MOV rd, rs` assembles to `OR rd, rs, rs` , and `NOT rd, rs, rmask` assembles to `XOR rd, rs, rmask` (the register `rmask` must already hold 0xFF).

### 2. Instruction-by-instruction (with the active data path)

Each page below shows the **same architecture graph** with only the wires used by that instruction drawn thick (solid = data/address, dashed = control); unused wires are faint dotted. Every instruction also uses the common _fetch_ wires (PC → ROM → decoder → control unit) and `pc_en` to advance the PC.

The signal table lists what the control unit drives during the **RUN** cycle, taken from the verified controlunit response table (Document 07).

|**Instruction**|**pc_en**|**pc_load**|**rf_we**|**mem_we**|**flags_we**|**wb_sel**|**retire**|**next FSM**<br>**state**|
|---|---|---|---|---|---|---|---|---|
|NOP|1|0|0|0|0|–|1|RUN|
|LDI|1|0|1|0|0|10 (imm8)|1|RUN|
|LD|1|0|1|0|0|01<br>(DMEM)|1|RUN|
|ST|1|0|0|1|0|–|1|RUN|
|ADD…SHR|1|0|1|0|1|00 (ALU)|1|RUN|
|CMP|1|0|0|0|1|–|1|RUN|
|JMP|1|1|0|0|0|–|1|RUN|
|Bcc taken /<br>not taken|1|1 / 0|0|0|0|–|1|RUN|
|IN / OUT|**0**|0|0|0|0|–|**0**|**IO_WAIT**|
|(RUN cycle)|||||||||
|IN / OUT|1|0|IN: 1, OUT:|0|0|11 (I/O)|1|RUN|
|(IO_WAIT,|||masked||||||
|ready)|||||||||
|HLT|1|0|0|0|0|–|1|**STOPPED**|

##### 2.1 `LDI rd, imm8` – load immediate

`rd ← imm8` . The 8-bit constant travels decoder → write-back mux ( `wb_sel = 10` ) → register-file write port. The ALU is idle. Flags are **not** changed. Example from the multiply program: `LDI R1, 13` (0x120D) → `R1 = 0x0D` .

![Figure 2.1](assets/fig-p0031-00.png)

_Figure 2.1 – Active path for LDI._

##### 2.2 `LD rd, [rs1]` – load byte

`rd ← DMEM[R[rs1]]` . `rs1` selects a register whose value ( `rd1` ) is the _address_ ; data memory reads combinationally; the byte goes through the write-back mux ( `wb_sel = 01` ) into `rd` . Flags unchanged. Example (case06): `LD R2,[R0]` with R0 = 0xFF returns the 0xA5 stored earlier.

![Figure 2.2](assets/fig-p0033-00.png)

_Figure 2.2 – Active path for LD._

##### 2.3 `ST [rs1], rs2` – store byte

`DMEM[R[rs1]] ← R[rs2]` . The register that holds the **data** is encoded in the **rd field** (bits 11:9); the `ra2` mux therefore selects `rd` instead of `rs2` for stores so that `rd2` is the store data. `rd1` is the address. `mem_we = 1` makes the byte land at the clock edge. No register is written and flags are unchanged.

![Figure 2.3](assets/fig-p0035-00.png)

_Figure 2.3 – Active path for ST._

##### 2.4 `ADD / SUB / AND / OR / XOR / SHL / SHR` – ALU operations

`rd ← rs1 op rs2` (for SHL/SHR only `rs1` is used). Both operands come from the register file; the opcode is fed straight into the ALU; the result returns through the write-back mux ( `wb_sel = 00` ) and the four ALU flags are stored ( `flags_we = 1` ) – all in the same clock edge. Example: `ADD R3, R3, R1` with R3 = 0, R1 = 13 gives R3 = 13, flags `0000` .

![Figure 2.4](assets/fig-p0037-00.png)

_Figure 2.4 – Active path for the ALU group._

##### 2.5 `CMP rs1, rs2` – compare

Identical to `SUB` except the result is **not written** ( `rf_we = 0` ) ; only the flags are stored. This is how conditions are produced: `CMP R2, R5` followed by `BEQ DONE` .

![Figure 2.5](assets/fig-p0039-00.png)

_Figure 2.5 – Active path for CMP._

##### 2.6 `JMP addr9` – unconditional jump

`PC ← addr9` at the clock edge ( `pc_en = 1` , `pc_load = 1` ) . Nothing else changes. The absolute address comes from the decoder's `addr9` field (bits 8:0) straight into the PC's `branch_addr` input.

![Figure 2.6](assets/fig-p0041-00.png)

_Figure 2.6 – Active path for JMP._

##### 2.7 `Bcc addr9` – conditional branch

The control unit selects one of the four flags with `cond[2:1]` , XORs it with `cond[0]` (invert), and if the result is 1 it asserts `pc_load` ; otherwise the PC just increments. The flags are only _read_ . (Gate-level drawing: Document 10, Figure G4.)

![Figure 2.7](assets/fig-p0043-00.png)

_Figure 2.7 – Active path for conditional branches._

##### 2.8 `IN rd, port` – read from a device

Two steps. **RUN cycle:** the decoder shows opcode 0xE; the FSM moves to IO_WAIT; the PC is frozen and nothing retires. **IO_WAIT cycle(s):** the CPU presents `io_port = imm8` and `io_rd = 1` , and watches `io_ready` . When `io_ready = 1` the instruction completes: `wb_sel = 11` routes `io_rdata` to register `rd` , the PC advances, `retire` pulses once, and the FSM returns to RUN.

![Figure 2.8](assets/fig-p0045-00.png)

_Figure 2.8 – Active path for IN._

##### 2.9 `OUT port, rs` – write to a device

Same two-step sequence, but the CPU drives `io_wdata = rd2` (the register named in the `rd` field, via the `ra2` mux) with `io_wr = 1` . The register file is **not** written (the CPU masks `rf_we` for OUT). The device captures the data when it is ready: for the LED register this happens at the clock edge ending the IO_WAIT cycle.

![Figure 2.9](assets/fig-p0047-00.png)

_Figure 2.9 – Active path for OUT._

##### 2.10 `HLT` and `NOP`

`HLT` retires once (so the trace shows it), then the FSM enters STOPPED, `halted` goes high and the CPU stays frozen until reset. `NOP` (0x0000) does nothing but advance the PC.

![Figure 2.10](assets/fig-p0049-00.png)

_Figure 2.10 – Active path for HLT / NOP: only fetch and decode are used._

### 3. The assembler

`tools/dsd8asm.py` is a **two-pass assembler** .

1. **Pass 1** walks the source, strips `;` comments, recognises `label:` definitions and assigns each instruction line its address (0, 1, 2 …). A duplicate label or unknown mnemonic is an error.

2. **Pass 2** encodes every instruction using the packing rules in Figure 1.1; a label used as a jump target is replaced by its address.

Rules worth remembering:

- registers are `R0` .. `R7` (also lower case); numbers may be decimal, `0x..` or `0b..` ;

-

- `LDI` immediates must fit in 8 bits, `IN/OUT` ports in 8 bits, `JMP/Bcc` addresses in 9 bits – otherwise the assembler stops with "does not fit";

- memory operands are written `[Rn]` and **only** register-indirect addressing exists;

-

- output is one 4-digit hexadecimal word per line (the `$readmemh` format) and an optional listing ( `-listing` ) with address, word and decoded text;

- command: `python3 tools/dsd8asm.py prog.asm -o prog.hex --listing prog.lst` .

##### 3.1 Worked example – `sample01_multiply.asm`

The program multiplies 13 × 7 by repeated addition and shows the product on the LEDs.

```asm
        LDI   R1, 13     ; multiplicand
        LDI   R2, 7      ; multiplier (counts down to zero)
        LDI   R3, 0      ; running product
        LDI   R4, 1      ; the constant 1 -- there is no "subtract immediate"
LOOP:   LDI   R5, 0
        CMP   R2, R5     ; has the multiplier reached zero?
        BEQ   DONE
        ADD   R3, R3, R1 ; product += multiplicand
        SUB   R2, R2, R4 ; multiplier -= 1
        JMP   LOOP
DONE:   OUT   0x02, R3   ; show the product on the LEDs
        HLT
```

|**Addr**|**Word**|**Instruction**|**Role**|
|---|---|---|---|
|0x000|`120D`|`LDI R1,13`|set multiplicand|
|0x001|`1407`|`LDI R2,7`|set loop counter|
|0x002|`1600`|`LDI R3,0`|product = 0|
|0x003|`1801`|`LDI R4,1`|constant 1|
|0x004|`1A00`|`LDI R5,0` (**LOOP**)|constant 0 for the compare|
|0x005|`B0A8`|`CMP R2,R5`|counter == 0 ?|
|0x006|`D00A`|`BEQ 0x00A`|exit when zero|
|0x007|`46C8`|`ADD R3,R3,R1`|product += 13|
|0x008|`54A0`|`SUB R2,R2,R4`|counter −= 1|
|0x009|`C004`|`JMP 0x004`|next iteration|
|0x00A|`E702`|`OUT 0x02,R3` (**DONE**)|LEDs ← product|
|0x00B|`F000`|`HLT`|stop|

**Instruction count:** 4 setup + 7 iterations × 6 instructions + 3 (the final LDI, CMP, BEQ) + OUT + HLT = **51 retired instructions** ; because `OUT` needs one extra IO_WAIT cycle the run takes **52 clock cycles** . The full instruction-by-instruction execution table (all 51 rows with register contents) is in Document 05, Appendix A.

### 4. Instruction timing summary

|**Class**|**Cycles**|**Why**|
|---|---|---|
|NOP, LDI, LD, ST, ALU, CMP, JMP, Bcc,<br>HLT|**1**|everything combinational before the<br>clock edge|
|IN/OUT to a board port (0x00–0x1F)<br>or any ready device|**2**(1 RUN + 1 IO_WAIT)|the FSM needs one cycle to see<br>opcode 0xE and one to present the<br>request|
|IN/OUT to SLOW_ECHO (0x40) with<br>delay_d_∈ 0..7|**3 + d**|the peripheral samples its counter on<br>the first request cycle and counts<br>down|
|Unmapped port|**2**|reads 0x00 / writes discarded, never<br>stalls|

(All verified from simulation waveforms; see Document 03.)

## Document 03 - Timing Diagrams

Real waveforms from the RTL simulation: instructions, branches, memory, I/O, debugger

### 1. How to read these timing diagrams

Every diagram in this document was **drawn from the real simulation of your RTL** (Icarus Verilog, VCD files of the conformance programs and of a scripted debugger session), not sketched by hand. Each column is **one clock cycle** and shows the value of each signal _during_ that cycle, i.e. just before the next rising edge. Remember the two rules that explain almost every picture:

1. **Combinational logic reacts immediately.** Inside one cycle the PC selects an instruction, the decoder slices it, the register file presents operands, the ALU computes. All of that is "in the same column".

2. **State changes only at the rising clock edge.** The result of the instruction shown in column _n_ (register, memory, flags, PC) is visible in column _n + 1_ . For example in T1 `LDI R2` is in column 5 and the new PC `002` appears in column 6.

Colour code: **black** = clock, **blue** = single-bit status (reset, retire, halted, ready), **orange** = control signals produced by the control unit, **grey hexagons** = buses (value written inside), **green hexagons** = decoded instruction, **purple** = FSM state. A red `X` means "undefined before the first clock edge / not loaded".

### 2. Timing basics of the DSD-8

|**Quantity**|**Value**|**Evidence**|
|---|---|---|
|Clock|one rising-edge clock; testbench<br>period 10 ns|`tb_dsd8`|
|Reset|synchronous, active low; released<br>after 4 clock edges in the harness;<br>during reset PC = 0 and nothing<br>retires|T1|
|Ordinary instruction|**1 cycle**(CPI = 1)|T1, T2, T4|
|Branch / jump|1 cycle; the target is in the PC from<br>the next cycle (no bubble, no delay<br>slot)|T2, T7|
|Load / store|1 cycle (memory read is<br>combinational, write is at the edge)|T3|
|IN / OUT, device ready at once|**2 cycles**= 1 RUN + 1 IO_WAIT|T5|
|IN / OUT to SLOW_ECHO|**3 + d**cycles,_d_= delay loaded (0–7)|T6|
|HLT|1 cycle to retire, next cycle<br>`halted =`<br>`1`|T6|
|Debug HALT latency|3 CPU clocks from request to stop|T8|
|Longest combinational path<br>(synthesised CPU)|28 gate levels|Document 10|

#### 3. Reset and the first instructions

![Figure T1](assets/fig-p0055-01.png)

_Figure T1 – Reset release and the first instructions of_ _`sample01_multiply` . While_ _`rst_n = 0` (cycles 0–3) the PC is held at 0 and_ _`pc_en` ,_ _`rf_we` ,_ _`retire` are all 0 because_ _`execution_enable` is low. At cycle 4 the first edge with_ _`rst_n = 1` executes_ _`LDI R1,13` :_ _`rf_we = 1` ,_ _`wb_sel = 2` (immediate),_ _`retire = 1` . From then on every cycle executes one instruction and the PC advances by one._

**What to notice.** `wb_sel` is `2` (binary 10, "immediate") for every LDI, and `0` (ALU) for the CMP/ADD/SUB. `flags_we` is 1 only for CMP (cycle 9) and the ADD/SUB (cycles 11, 12) – the LDIs and the branch do not touch the flags. `BEQ` at cycle 10 is _not taken_ because the zero flag is 0, so `pc_load` stays 0 and the PC moves from `006` to `007` .

#### 4. Loop, branch and jump timing

![Figure T2](assets/fig-p0057-01.png)

_Figure T2 – One and a half iterations of the multiply loop._ _`JMP 0x004` (cycles 13 and 19; the program has 7 of them) is the only cycle in each iteration with_ _`pc_load = 1` ; in the following cycle the PC already shows_ _`004` and the instruction at 0x004 is on the bus. There is no pipeline, hence no branch penalty._

![Figure T7](assets/fig-p0058-00.png)

_Figure T7 –_ _`case04_branch_conditions` ._ _`CMP R1,R2` writes the flags register at the end of its cycle; the_ _`BEQ` in the next cycle reads the new flags,_ _`branch_taken` becomes 1 and_ _`pc_load` follows. A branch never writes the flags_ _(_ _`flags_we = 0` ) ._

#### 5. ALU operations and the flags register

![Figure T4](assets/fig-p0059-01.png)

_Figure T4 –_ _`case03_arithmetic_edges` . The_ _`alu_flags` row is the combinational flag output of the ALU for the current operands; the_ _`flags reg` row is the stored architectural flags. They differ by exactly one cycle: the ALU flags of an instruction are copied into the register at the end of that instruction's cycle, and only if_ _`flags_we = 1` . Flags are shown as_ _`ZNCV` ._

Reading examples from T4 (values taken from the simulation): `ADD 0xFF + 0x01` → result `00` , flags `1010` (Z = 1, C = 1); `ADD 0x7F + 0x01` → `80` , flags `0101` (N = 1, V = 1: positive + positive = negative is a signed overflow); `SUB 0x80 − 0x01` → `7F` , flags `0011` (C = 1 means _no borrow_ , V = 1 because negative − positive gave a positive).

#### 6. Memory access timing

![Figure T3](assets/fig-p0061-01.png)

_Figure T3 –_ _`case06_memory_roundtrip` . The store and the load each take one cycle. During the ST cycle_ _`mem_we = 1` , the address_ _(_ _`rf_rd1` = R0 = 0xFF) and the data_ _(_ _`rf_rd2` = R1 = 0xA5) are stable, and the byte is written at the end of the cycle. In the LD cycle the combinational read_ _`mem_rdata` already shows_ _`A5` , and_ _`wb_sel = 1` routes it into R2 at the end of the cycle._

#### 7. I/O timing

![Figure T5](assets/fig-p0062-01.png)

_Figure T5 –_ _`case08_io_and_registers` : IN/OUT to board ports. Each I/O instruction occupies two columns: the_ **_RUN_** _column in which opcode 0xE is recognised (no retire, PC frozen next) and one_ **_IO_WAIT_** _column in which_ _`io_rd` or_ _`io_wr` is asserted and_ _`io_ready` is already 1, so the instruction retires at the end of that cycle._ _`OUT 0x02,R7` stores 0x67 in the LED register at that edge_ _(_ _`leds` row)._

![Figure T6](assets/fig-p0063-00.png)

_Figure T6 –_ _`case09_io_wait` : the stall mechanism and the end of the program._ _`OUT 0x40` : the peripheral loads_ _`slow_echo_delay = 2` in the first request cycle, counts 2 → 1 → 0, then raises_ _`periph_ready` ; the CPU waits 4 IO_WAIT cycles (5 cycles in all)._ _`IN 0x40` : delay 7 → 9 IO_WAIT cycles (10 in all). While_ _`io_ready =`_ _`0` ,_ _`pc_en` and_ _`retire` stay 0 and the request_ _(_ _`io_rd` /_ _`io_wr` ) is held. After the_ _`XOR` ,_ _`HLT` retires and the FSM enters STOPPED_ _(_ _`halted = 1` ) ; the "X" instruction in the last column is simply an unprogrammed ROM word._

**The stall formula.** For SLOW_ECHO with loaded delay _d_ : IO_WAIT lasts _d + 2_ cycles, so the instruction takes **1 + (d + 2) = 3 + d cycles** (min 3, max 10). The extra "+2" comes from the cycle in which the request first arrives ( `slow_echo_busy` is still 0, so `periph_ready` is 0) and the cycle in which the counter has reached 0 and `periph_ready` finally rises. For board ports and unmapped ports `io_ready` is 1 immediately and the instruction takes 2 cycles.

### 8. Cycle counts and CPI of the 12 conformance programs

|**Program**|**Instructions**|**Cycles**|**IO_WAIT cycles**|**CPI**|
|---|---|---|---|---|
|case03_arithmetic_edges|11|11|0|1.000|
|case04_branch_conditions|28|28|0|1.000|
|case05_shifts_and_cmp|10|10|0|1.000|
|case06_memory_roundtrip|11|11|0|1.000|
|case07_zero_memory|5|5|0|1.000|
|case08_io_and_registers|12|17|5|1.417|
|case09_io_wait|5|18|13|3.600|
|case10_unmapped_io|6|8|2|1.333|
|case11_flags_preserved|13|14|1|1.077|
|case12_jump_and_logic|10|10|0|1.000|
|sample01_multiply|51|52|1|1.020|
|sample02_popcount|44|45|1|1.023|

_(Cycles are the active cycles from reset release until the cycle before_ _`halted` , measured from the VCD files. CPI = cycles ÷ instructions.)_ Every program without I/O has CPI exactly 1.000, which is the signature of a single-cycle design; only the I/O instructions add cycles.

![Figure 8.1](assets/fig-p0065-00.png)

_Figure 8.1 – Instructions versus clock cycles per program._

### 9. Debugger timing (CPU clock domain)

The debugger inputs come from the slower, independent **TCK** domain. Each request therefore passes through **two flip-flops** (a "meta" and a "sync" flop) in the CPU clock domain before it is used – the standard two-flop synchroniser that prevents metastability from reaching the logic.

![Figure T8](assets/fig-p0067-00.png)

_Figure T8 – Debug HALT._ _`debug_halt_request` rises at cycle 414 (set by the TAP on a TCK edge),_ _`halt_meta` follows at 415,_ _`halt_sync` at 416 and_ _`debug_stopped` is set at 417. The instruction on the bus at cycle 416_ _(_ _`ADD` ) still retires; from cycle 417_ _`execution_enable = 0` ,_ _`retire = 0` and the PC is frozen at 0x003 – the_ _`JMP` shown at 0x003 has_ **_not_** _executed. Halt latency = 3 CPU clock cycles after the request._

![Figure T9](assets/fig-p0068-00.png)

_Figure T9 – Single-step. The TAP toggles_ _`debug_step_request` (cycle 1561); the toggle passes the synchroniser_ _(_ _`step_sync` , then the delayed copy_ _`step_sync_d` ) and the difference_ _`step_sync != step_sync_d` for one cycle clears_ _`debug_stopped` and sets_ _`step_active` . During that one cycle_ _`execution_enable = 1` and_ _`retire =`_ _`1` – exactly one instruction_ _(_ _`JMP 0x002` ) executes – and then_ _`debug_stopped` returns to 1 with the PC at 0x002._

![Figure T10](assets/fig-p0069-00.png)

_Figure T10 – Breakpoint at 0x002. The 9-bit comparator_ _`imem_addr == break_addr_sync` fires in the cycle in which the PC reaches 0x002_ _(_ _`breakpoint_hit = 1` ). While it is high_ _`run_allowed = 0` , so the instruction at 0x002 is_ **_not_** _executed, and in the next cycle_ _`debug_stopped = 1` . After a resume,_ _`breakpoint_skip` suppresses the comparator for the first instruction so the CPU can leave the breakpoint address._

#### 10. Debugger timing (TCK domain – the serial scan)

![Figure T11](assets/fig-p0070-01.png)

_Figure T11 – Loading the instruction register. TMS = 1,1,0,0 moves the TAP from Run-Test/Idle to Shift-IR through Select-DR, Select-IR and Capture-IR. CaptureIR loads_ _`0001` into the 4-bit shift register; four TDI bits are then shifted in (least-significant bit first, TMS = 1 on the last bit); Update-IR copies the new value into_ _`current_ir` ._

![Figure T12](assets/fig-p0071-00.png)

_Figure T12 – Reading the 32-bit IDCODE. Capture-DR loads_ _`0x44534438` ("DSD8" in ASCII) into the data shift register; every TCK in Shift-DR moves it one bit to the right and the least-significant bit appears on TDO. The host samples TDO before each rising TCK._

**Why a full scan takes so long.** An instruction scan plus a 32-bit data scan needs roughly 50 TCK cycles (state walks + 4 + 32 shifts + exits). With the debug testbench's TCK 4× slower than the CPU clock, that took about 1,900 ns, i.e. ≈ 190 CPU cycles – this is why the CPU is normally _halted before_ registers are read.

### 11. Critical path and the maximum clock

The synthesised CPU's longest combinational path is **28 gate levels** (Yosys `ltp` on the flattened netlist). It runs from the register/ROM/RAM outputs through the ALU and the write-back mux to the register-file write data. Because the whole instruction is one cycle, **the clock period must cover this entire path plus register set-up time** . A shorter clock would require pipelining (not done in this design, on purpose, to keep CPI = 1 and the control trivial). The exact frequency depends on the target technology library or FPGA and was not measured here.

## Document 04 - Module-by-Module Response

Real stimulus and response tables for every module, produced by simulation

### 1. What "module response" means here

For every module this document answers the question **"if I apply this input, what exactly comes out?"** The tables are not hand-calculated: each one was produced by a small self-written testbench that drove the _real_ RTL file of the module (Icarus Verilog) and printed what the module produced. Where a module is clocked, the table says whether the output shown is _before_ or _after_ the clock edge. The testbenches themselves ( `tb_char_*.v` ) are included in the delivered ZIP so every table can be regenerated.

Reading convention: all numbers are hexadecimal unless written with a prefix; flags are always shown in the order **Z N C V** .

### 2. `instr_decoder` – combinational slicing

Input: the 16-bit instruction word. Output: all fields at once.

|**Instruction**<br>**word**|**Meaning**|**opcode**|**rd / cond**|**rs1**|**rs2**|**imm8 /**<br>**port**|**addr9**|**io_dir**|
|---|---|---|---|---|---|---|---|---|
|`0x110D`|`LDI`<br>`R0,0xd`|1|0|4|1|0x0D|0x10D|1|
|`0x4650`|`ADD`<br>`R3,R1,R2`|4|3|1|2|0x50|0x050|0|
|`0x2440`|`LD R2,`<br>`[R1]`|2|2|1|0|0x40|0x040|0|
|`0x3240`|`ST`<br>`[R1],R1`|3|1|1|0|0x40|0x040|0|
|`0x5A90`|`SUB`<br>`R5,R2,R2`|5|5|2|2|0x90|0x090|0|
|`0xB290`|`CMP R2,R2`|B|1|2|2|0x90|0x090|0|
|`0xC004`|`JMP 0x004`|C|0|0|0|0x04|0x004|0|
|`0xD00A`|`BEQ 0x00a`|D|0|0|1|0x0A|0x00A|0|
|`0xE340`|`OUT`<br>`0x40,R1`|E|1|5|0|0x40|0x140|1|
|`0xE440`|`IN`<br>`R2,0x40`|E|2|1|0|0x40|0x040|0|
|`0xF000`|`HLT`|F|0|0|0|0x00|0x000|0|
|`0x0000`|`NOP`|0|0|0|0|0x00|0x000|0|
|`0x9250`|`SHL R1,R1`|9|1|1|2|0x50|0x050|0|
|`0xA250`|`SHR R1,R1`|A|1|1|2|0x50|0x050|0|

###### What to notice.

- The decoder _always_ outputs every field. For `0xC004` (JMP) the `rd` , `rs1` , `rs2` columns show 0 simply because those bits are 0; they are present but ignored.

- `0xE340` (OUT) and `0xE440` (IN) differ only in bit 8: `io_dir = 1` for OUT, `0` for IN. Port number is in both cases `0x40` .

- The `rs1` and `port` fields overlap (bits 7:6), and `addr9` overlaps `rs1` / `rs2` – that is legal because only one interpretation is used per opcode.

- `0x110D` is a deliberately unusual word (an `LDI` whose bit 8 is set; the assembler never produces it). It shows that `io_dir` is simply wire `IR[8]` : it is 1 here, but it only has a meaning when the opcode is 0xE.

- The module contains **no logic gates at all** (confirmed by synthesis: 0 cells).

-

### 3. `prog_counter`

|**Step**|**pc_en**|**pc_load**|**branch_addr**|**PC after the clock edge**|
|---|---|---|---|---|
|pc_en=0 (hold)|0|0|000|`000`|
|pc_en=1 pc_load=0 (increment)|1|0|000|`001`|
|increment again|1|0|000|`002`|
|pc_en=1 pc_load=1 (load 0AB)|1|1|0AB|`0AB`|
|load 1FF|1|1|1FF|`1FF`|
|increment past 1FF (wrap)|1|0|000|`000`|
|reset|x|x|x|`000`|

This is the complete behaviour: hold, increment, load, 9-bit wrap-around (0x1FF + 1 = 0x000) and synchronous reset. The PC is the only module whose output also drives the address of the instruction ROM, so these steps are literally the instruction-sequencing of the machine.

### 4. `register_file`

|**Situation**|**rd1**|**rd2**|
|---|---|---|
|before edge: write R3<=5A, read R3 (same cycle)|00|00|
|after edge: read R3|5a|5a|
|we=0 write to R5 ignored; read R5 / R3|00|5a|
|write R0<=77 then read R0 / R3|77|5a|
|reset clears all; read R3 / R0|00|00|

**Key behaviours demonstrated:** (1) the read in the same cycle as a write returns the _old_ value ( `00` ) , the _new_ value ( `5A` ) appears only after the clock edge; (2) `we = 0` blocks a write completely; (3) any register, including R0, can be written; (4) reset clears everything to 0x00.

### 5. `alu` – every operation with real operands

Columns: operation (opcode), operand A ( `rd1` ) , operand B ( `rd2` ) , result, flags **Z N C V** . Rows marked ★ are the textbook corner cases.

|**Opcode**|**Operation**|**A**|**B**|**Result**|**Z N C V**|**Comment**|
|---|---|---|---|---|---|---|
|0x4|ADD|05|03|**08**|`0000`||
|**Opcode**<br>0x4|**Operation**<br>ADD|**A**<br>FF|**B**<br>01|**Result**<br>**00**|**Z N C V**<br>`1010`|**Comment**<br>★ carry out, result wraps to<br>zero → Z=1 C=1|
|---|---|---|---|---|---|---|
|0x4|ADD|7F|01|**80**|`0101`|★<br>positive+positive=negative<br>→ N=1 V=1|
|0x4|ADD|80|80|**00**|`1011`|★ negative+negative:<br>carry and overflow|
|0x5|SUB|05|03|**02**|`0010`|plain subtract, C=1 = no<br>borrow|
|0x5|SUB|03|05|**FE**|`0100`|★ borrow: C=0, result<br>negative|
|0x5|SUB|80|01|**7F**|`0011`|★ negative−positive<br>overflows → V=1|
|0x5|SUB|05|05|**00**|`1010`|★ equal operands → Z=1|
|0x6|AND|F0|0F|**00**|`1000`|disjoint masks → 0|
|0x6|AND|FF|01|**01**|`0000`||
|0x7|OR|F0|0F|**FF**|`0100`|N set by bit 7 of result|
|0x8|XOR|FF|FF|**00**|`1000`|x ^ x = 0|
|0x8|XOR|AA|55|**FF**|`0100`|complementary patterns|
|0x9|SHL|81|00|**02**|`0010`|carry = old bit 7 (1)|
|0x9|SHL|40|00|**80**|`0100`|bit 6 moves to bit 7 → N=1|
|0xA|SHR|81|00|**40**|`0010`|carry = old bit 0 (1), logical<br>(no sign fill)|
|0xA|SHR|02|00|**01**|`0000`|carry = 0|
|0xB|CMP|05|05|**00**|`1010`|CMP result is computed but<br>not stored by the CPU|
|0xB|CMP|02|01|**01**|`0010`||
|0xB|CMP|00|01|**FF**|`0100`|0−1 = 0xFF, borrow|
|0x0|(0x0 unused)|AA|55|**00**|`1000`|unused opcodes give 0 and<br>Z=1|
|0x1|(0x1 unused)|AA|55|**00**|`1000`||
|0xF|(0xF unused)|AA|55|**00**|`1000`||

Flag rules recap: Z = result is zero; N = result bit 7; C = carry out (ADD), no-borrow (SUB/CMP), shiftedout bit (SHL/SHR), always 0 for AND/OR/XOR; V = signed overflow for ADD/SUB/CMP, always 0 otherwise. The ALU also has **80,000+ automatically checked** cases against an independent model (Document 08).

### 6. `flags_reg`

|**Action**|**flags_we**|**flags_in**|**flags_out after the edge**|
|---|---|---|---|
|reset|0|x|`0000`|
|load 1010 (we=1)|1|1010|`1010`|
|new input 0101 but we=0|0|0101|`1010`|
|we=1 input 0101|1|0101|`0101`|
|reset again|x|x|`0000`|

The register loads _only_ when `flags_we = 1` ; with `flags_we = 0` the new input is ignored. This is the hardware reason why `LDI` , `LD` , `IN` and branches preserve the flags.

### 7. `data_memory`

|**Action**|**rdata**|
|---|---|
|read never-written 0xD7|`00`|
|before edge: write FF<=A5 (we=1) read FF|`00`|
|after edge: read FF|`A5`|
|we=0 data 11 ignored; read FF|`A5`|
|write 00<=3C then read 00|`3C`|
|read FF again (independent cell)|`A5`|

Combinational read (the value appears _before_ the clock edge, i.e. in the same cycle as the address), clocked write (the stored value appears after the edge), unwritten cells read 0x00, cells are independent.

### 8. `control_unit` – the complete response

Output bit order in the table: `pc_en pc_load rf_we mem_we io_rd io_wr flags_we retire` , then `wb_sel` and `halted` . In this table the branch condition is `000` with flags `0000` , so a `BEQ` is _not_ taken.

|**FSM**<br>**state**|**Opcode**|**io_ready**|**pc_en**|**pc_load**|**rf_we**|**mem_we**|**io_rd**|**io_wr**|**flags_we**|**retire**|**wb_sel**|**halted**|
|---|---|---|---|---|---|---|---|---|---|---|---|---|
|RUN|0x0<br>NOP|0|1|0|0|0|0|0|0|1|00|0|
|RUN|0x1 LDI|0|1|0|1|0|0|0|0|1|10|0|
|RUN|0x2 LD|0|1|0|1|0|0|0|0|1|01|0|
|RUN|0x3 ST|0|1|0|0|1|0|0|0|1|00|0|
|RUN|0x4<br>ADD|0|1|0|1|0|0|0|1|1|00|0|
|RUN|0x5<br>SUB|0|1|0|1|0|0|0|1|1|00|0|
|RUN|0x6<br>AND|0|1|0|1|0|0|0|1|1|00|0|
|RUN|0x7 OR|0|1|0|1|0|0|0|1|1|00|0|
|RUN|0x8<br>XOR|0|1|0|1|0|0|0|1|1|00|0|
|RUN|0x9 SHL|0|1|0|1|0|0|0|1|1|00|0|
|RUN|0xA<br>SHR|0|1|0|1|0|0|0|1|1|00|0|
|RUN|0xB<br>CMP|0|1|0|0|0|0|0|1|1|00|0|
|RUN|0xC JMP|0|1|1|0|0|0|0|0|1|00|0|
|RUN|0xD Bcc|0|1|0|0|0|0|0|0|1|00|0|
|RUN|0xE IN/<br>OUT|0|0|0|0|0|0|0|0|0|00|0|
|RUN|0xF HLT|0|1|0|0|0|0|0|0|1|00|0|
|IO_WAIT|0xE IN/<br>OUT|0|0|0|0|0|1|1|0|0|00|0|
|IO_WAIT|0xE IN/<br>OUT|1|1|0|1|0|1|1|0|1|11|0|
|STOPPED|0x0<br>NOP|0|0|0|0|0|0|0|0|0|00|1|
|STOPPED|0x4<br>ADD|1|0|0|0|0|0|0|0|0|00|1|

###### Reading the rows.

- **RUN, opcodes 0–D and F:** `pc_en = 1` and `retire = 1` : one instruction per cycle. The other outputs follow the instruction class (LDI/LD: `rf_we` ; ST: `mem_we` ; 4–B: `flags_we` ; 4–A also `rf_we` ; C: `pc_load` ) .

- **RUN, opcode 0xE:** _everything is 0_ – the control unit only moves the FSM to IO_WAIT. Nothing may be written and the instruction must not retire yet.

- **IO_WAIT,** **`io_ready = 0` :** `io_rd = io_wr = 1` (request held), `pc_en = 0` , `retire = 0` . The CPU masks one of the two lines with `io_dir` .

- **IO_WAIT,** **`io_ready = 1` :** `pc_en = 1` , `rf_we = 1` (the CPU suppresses it for OUT), `retire = 1` , `wb_sel = 11` .

- **STOPPED:** all outputs 0, `halted = 1` , whatever the opcode.

-

##### 8.1 Branch decision – both flag extremes

For opcode 0xD the table shows `pc_load` for each condition code with all flags 0 and with all flags 1:

|**cond**|**Mnemonic**|**flags = 0000 → pc_load**|**flags = 1111 → pc_load**|
|---|---|---|---|
|000|BEQ|0|1|
|001|BNE|1|0|
|010|BCS|0|1|
|011|BCC|1|0|
|100|BMI|0|1|
|101|BPL|1|0|
|110|BVS|0|1|
|111|BVC|1|0|

##### 8.2 Exhaustive check

A second, independent Boolean model of the control unit (written from the specification, see Document 10 §10.3) was compared with the RTL over **every** combination of 4 FSM states × 16 opcodes × 8 conditions × 16 flag values × 2 `io_ready` values, plus the next-state function: **16512 checks, 0 mismatches.**

### 9. `io_bus` and the peripherals

Each row is one access made by a testbench to the real `io_bus` + `dsd8_ref_peripherals` pair. "Stall cycles" = number of cycles in which `io_ready` was 0 before the access was accepted. Switches were set to 0xA7 and buttons to `10110` .

|**Access**|**Port**|**Write data**|**Read data**|**Stall cycles**|**Board registers**<br>**after the**<br>**access**|
|---|---|---|---|---|---|
|read|0x00 (SWITCHES)|–|A7|0|`leds=00 seg=00`<br>`en=00`|
|read|0x01 (BUTTONS)|–|16|0|`leds=00 seg=00`<br>`en=00`|
|write|0x02 (LEDS)|5B|–|0|`leds=5b seg=00`<br>`en=00`|
|write|0x10<br>(SEG_VALUE)|0C|–|0|`leds=5b seg=0c`<br>`en=00`|
|write|0x11<br>(SEG_ENABLE)|0F|–|0|`leds=5b seg=0c`<br>`en=0f`|
|write|0x20 (UART_TX)|41|–|0|`leds=5b seg=0c`<br>`en=0f`|
|read|0x21 (UART_RX)|–|00|0|`leds=5b seg=0c`<br>`en=0f`|
|read|0x22<br>(UART_STATUS)|–|00|0|`leds=5b seg=0c`<br>`en=0f`|
|write|0x31<br>(TIMER_CTRL)|01|–|0|`leds=5b seg=0c`<br>`en=0f`|
|read|0x30<br>(TIMER_COUNT)|–|05|0|`leds=5b seg=0c`<br>`en=0f`|
|write|0x31<br>(TIMER_CTRL)|02|–|0|`leds=5b seg=0c`<br>`en=0f`|
|read|0x30<br>(TIMER_COUNT)|–|00|0|`leds=5b seg=0c`<br>`en=0f`|
|write|0x40<br>(SLOW_ECHO)|A6|–|2|`leds=5b seg=0c`<br>`en=0f`|
|read|0x40<br>(SLOW_ECHO)|–|A6|5|`leds=5b seg=0c`<br>`en=0f`|
|write|0x40<br>(SLOW_ECHO)|12|–|6|`leds=5b seg=0c`<br>`en=0f`|
|read|0x40<br>(SLOW_ECHO)|–|12|5|`leds=5b seg=0c`<br>`en=0f`|
|write|0x7F<br>(unmapped)|99|–|0|`leds=5b seg=0c`<br>`en=0f`|
|read|0x7F<br>(unmapped)|–|00|0|`leds=5b seg=0c`<br>`en=0f`|
|write|0x05<br>(unmapped)|99|–|0|`leds=5b seg=0c`<br>`en=0f`|
|read|0x05<br>(unmapped)|–|00|0|`leds=5b seg=0c`<br>`en=0f`|
|write|0x03<br>(unmapped)|99|–|0|`leds=5b seg=0c`<br>`en=0f`|
|read|0x03<br>(unmapped)|–|00|0|`leds=5b seg=0c`<br>`en=0f`|

###### Observations.

- Board ports (0x00–0x11) and the UART/timer/unmapped ports never stall (0 stall cycles).

-

- `SLOW_ECHO` (0x40) stalls for a _different_ number of cycles on every access (2, 5, 6, 5 here) because the delay comes from a free-running counter sampled when the request starts. Stall cycles = _d_ + 1, so the CPU spends _d_ + 2 cycles in IO_WAIT.

- A write to an unmapped port is silently discarded and a read returns 0x00 – the CPU is never blocked (a requirement: "no port may hold `io_ready` low indefinitely").

- A write to the LED/seven-segment registers takes effect at the clock edge that completes the access (the _Board registers_ column shows the state after it).

### 10. Whole-CPU response: the retire interface

The complete CPU reports every completed instruction on the retire interface. The conformance harness turns each pulse into one trace line with this layout:

```
seq pc ir rf_we rf_addr rf_data mem_we mem_addr mem_data flags
```

Example: the first lines produced by the RTL for `case06_memory_roundtrip` (store and load at address 0xFF):

```
0001 000 10ff 1 0 ff 0 00 00 0000
0002 001 12a5 1 1 a5 0 00 00 0000
0003 002 3200 0 0 00 1 ff a5 0000
0004 003 2400 1 2 a5 0 00 00 0000
0005 004 1600 1 3 00 0 00 00 0000
0006 005 183c 1 4 3c 0 00 00 0000
0007 006 38c0 0 0 00 1 00 3c 0000
0008 007 2ac0 1 5 3c 0 00 00 0000
0009 008 1cff 1 6 ff 0 00 00 0000
0010 009 2f80 1 7 a5 0 00 00 0000
0011 00a f000 0 0 00 0 00 00 0000
```

The line `0003 002 3200 0 0 00 1 ff a5 0000` is the store: no register write, memory write of `A5` to address `FF` . The next line ( `2440` - style LD) shows the register write of the loaded byte. Because the _golden_ simulator produces the same lines, any difference in any field of any instruction is detected (Document 08).

## Document 05 - Workflow and Implementation Chart

Project workflow diagrams, giant implementation chart, history, full program execution

### 1. The big picture: how this project was built, end to end

The project follows the standard **specification → implementation → verification → extension → validation** path for a hardware design. This document shows that path as diagrams (workflow), as a single large chart (implementation chart), and as a concrete run of a real program through the machine.

![Figure 1.1](assets/fig-p0085-00.png)

_Figure 1.1 – Development flow of the DSD-8 project. Dashed arrows are the loops "test fails → fix the RTL → test again"._

|**Stage**|**What was done**|**Evidence in the project**|
|---|---|---|
|**Specification**|The ISA, instruction formats, flag<br>definitions and I/O map are fixed by<br>the course specification (section<br>numbers are quoted in the file<br>headers: ISA §3, ALU §2.3/§5.7, I/O<br>§7).|headers of every<br>`rtl/*.v`|
|**Starter kit**|The first commit contains stub<br>modules with the_frozen port lists_<br>and<br>`TODO` comments, the assembler,<br>the golden Python simulator, the<br>conformance harness, the reference<br>peripherals and two worked example<br>programs.|git commit<br>`1617907` (2026-10-20)|
|**Planning**|A README with architecture overview<br>and workflow, and a proposal for the<br>add-on (a lightweight JTAG-<br>compatible debug port) were<br>committed.|commits of 2026-10-27,<br>`docs/`<br>`built_in_debugger_novelty.md`|
|**Module implementation**|Each member implemented the<br>modules assigned to them (A:<br>decoder, PC, instruction memory; B:<br>ALU, register file, flags; C: control<br>unit, data memory, I/O bus); the<br>integration(<br>`dsd8_cpu`,<br>`dsd8_top`)is<br>shared.|final<br>`rtl/*.v` (stub = 42-line ALU<br>with TODO → 77-line ALU)|
|**Unit tests**|The ALU test was extended to 10,000<br>pseudo-random operand pairs per<br>operation; an I/O-stall test and two<br>debugger tests were added.|`tb/tb_alu_example.v`,<br>`tb_io_stall.v`,<br>`tb_debug_cpu.v`,<br>`tb_debug_tap.v`|
|**Conformance**|Ten directed assembly programs<br>were added to the two given<br>samples, giving 12 programs whose<br>RTL trace must equal the golden-<br>model trace line for line.|`tests/conformance/`|
|**Add-on**|A JTAG-style TAP, debug request<br>synchronisers, breakpoint<br>comparator, single-step logic,<br>shadow registers and an 8-entry<br>trace buffer were added (Document<br>06).|`rtl/dsd8_debug_tap.v`,<br>`rtl/`<br>`dsd8_debug_top.v`,debug part of<br>`rtl/dsd8_cpu.v`|
|**Lint and automation**|`verilator -Wall` lint,<br>`make` targets,<br>a pre-push hook and CI instructions.|`scripts/lint.sh`,<br>`Makefile`,<br>`githooks/pre-push`,<br>`CONTRIBUTING.md`|
|**Validation**(2026-12-01)|Full lint, 4 unit tests, 12 conformance<br>programs; a VCD of<br>`sample01_multiply` was opened in<br>GTKWave; a Mermaid diagram guide<br>was written.|`WORK_LOG.md`,<br>`docs/`<br>`dsd8_project_diagrams.md`|
|**Gate level**(this report)|Yosys synthesis to AND/OR/XOR/MUX/<br>flip-flop level, netlist simulation of all<br>12 programs, gate-count and critical-<br>path numbers, mutation study of the<br>test suite.|Documents 08, 09, 10|

### 2. The implementation chart

The next page is the large one-page chart of the whole project: phases on top, one row per component (owner, role, starter state, final state, size, gate count, what verifies it) and the headline results at the bottom.

###### ::: wide tall

![Figure 2.1](assets/fig-p0087-03.png)

_Figure 2.1 – DSD-8 project implementation chart. Dates are only those recorded in git/WORK_LOG; everything else is ordered by dependency._ :::

### 3. The toolchain workflow

The same pipeline is used by the author, the Makefile and the CI: **assemble → simulate the golden model → simulate the RTL → compare the traces** .

![Figure 3.1](assets/fig-p0088-00.png)

_Figure 3.1 – From an assembly file to a PASS/FAIL verdict._

-

   - `tools/dsd8asm.py` turns the `.asm` into a `.hex` image (one 4-digit word per line).

- `tools/dsd8sim.py` runs the **golden model** – an independent Python statement of the instruction set – and writes `gold.trace` , one line per retired instruction.

- `iverilog` compiles `rtl/*.v + sim/peripherals.v + tb/tb_dsd8.v` ; `vvp` runs it with `+IMAGE=<hex>` and the testbench writes `dut.trace` from the CPU's retire interface.

- `scripts/run_conformance.py` compares the two traces **line by line** and prints the first difference if any. `--vcd file.vcd` additionally records all waveforms for GTKWave.

#### 4. The instruction cycle workflow and the debug-session workflow

![Figure 4.1](assets/fig-p0090-01.png)

_Figure 4.1 – Workflow of one instruction inside the processor (same as Document 01 Figure 3.1)._

![Figure 4.2](assets/fig-p0091-00.png)

_Figure 4.2 – Workflow of a debugging session through the TAP (details and a real log in Document 06)._

#### 5. Team workflow and automation

![Figure 5.1](assets/fig-p0092-01.png)

_Figure 5.1 – Contribution workflow described in_ _`CONTRIBUTING.md` : a pre-push hook runs lint and tests locally, CI repeats them, the module owner reviews, and milestone tags make the conformance result authoritative._

##### 5.1 Everyday commands

|**Command**|**What it does**|
|---|---|
|`make lint`|`verilator --lint-only -Wall` on<br>`dsd8_top` and on<br>`dsd8_debug_top` (needs a Unix-like shell)|
|`make test`|`python3 scripts/run_unit_tests.py` – compiles and<br>runs the four unit testbenches, looks for<br>`TESTBENCH: PASS`|
|`make conformance`|`python3 scripts/run_conformance.py` – assemble,<br>golden-run, RTL-run, compare all 12 programs|
|`make waveform PROGRAM=sample01_multiply`|conformance run of one program with a VCD in<br>`build/`<br>`waveforms/`|
|`make all`|lint + test + conformance|
|`make clean`|delete<br>`build/`|
|`python3 scripts/run_conformance.py <name> --vcd`<br>`x.vcd`|one program, with waveform|
|`python3 tools/dsd8asm.py prog.asm -o prog.hex --`<br>`listing prog.lst`|assemble a program|

##### 5.2 Repository map

|**Path**|**Content**|
|---|---|
|`rtl/`|all synthesisable Verilog (13 files)|
|`sim/peripherals.v`|simulation-only UART/timer/SLOW_ECHO models|
|`tb/`|testbenches(<br>`tb_dsd8`,<br>`tb_alu_example`,<br>`tb_io_stall`,<br>`tb_debug_cpu`,<br>`tb_debug_tap`)|
|`tests/conformance/`|12 assembly programs|
|`tools/`|assembler and golden simulator|
|`scripts/`|lint, unit-test runner, conformance runner, hook installer|
|`githooks/`|`pre-push` hook|
|`doc/`|report templates (bug log, design report, verification<br>report)|
|`docs/`|add-on proposal, Mermaid diagram guide|
|`WORK_LOG.md`|dated record of work and results|
|`build/`|generated files (traces, VCDs)|

### 6. Project history and an important warning

Recorded history (from `git log` and `WORK_LOG.md` ) :

|**Date**|**Event**|
|---|---|
|2026-10-20|Starter kit uploaded (stub RTL, tools, harness, samples).|
|2026-10-27|README with architecture overview and workflow; add-on<br>proposal added, removed and replaced by the JTAG-<br>compatible debug-port proposal.|
|2026-11-19|Four local "checkpoint" snapshots (hidden refs under<br>`refs/agents/…`)taken during a tool session; they already<br>contain the implemented RTL, the debug TAP and the<br>extra tests.|
|2026-12-01|Validation run (lint, 4/4 unit tests, 12/12 conformance,<br>GTKWave waveform) and the diagram guide, both logged<br>in<br>`WORK_LOG.md`.A first attempt of<br>`make all` stopped at<br>`make lint` because the lint script needs a Unix-like shell<br>and Windows tried to start a WSL without a Linux<br>distribution; the same Verilator commands were then run<br>natively in PowerShell and passed.|

**Warning – the finished design is not on** **`main` .** In the repository you gave me, the branch `main` and `origin/main` (GitHub) both still point to the **27 October** commit, i.e. to the stub files and the proposal text. The working RTL, the debugger, the extra testbenches and the 10 extra test programs exist only as **21 modified and 17 new, uncommitted files** in your working folder (plus four localonly checkpoint snapshots). If that folder is lost, the implementation is lost. Before you submit: `git add -A` , `git commit` , `git push` , and tag the milestone. Also note that `README.md` lists `.github/` workflows, a `.gitignore` and `tests/README.md` , which were **not in the ZIP you uploaded** (they may simply have been left out when zipping; check that they exist in your real folder). `CONTRIBUTING.md` also says that grading reads the **tagged** commit, not whatever is on `main` .

### Appendix A – Complete execution of `sample01_multiply` (all 51 instructions)

Produced from the RTL retire trace (identical to the golden trace). Registers R1–R5 are shown **after** each instruction; R0, R6, R7 stay 0. Flags are `ZNCV` after the instruction. Final result: R3 = 91 = 0x5B (13 × 7), LEDs = 0x5B, 51 instructions in 52 clock cycles (the `OUT` takes two cycles).

|**#**|**PC**|**Word**|**Instruction**|**Register**<br>**written**|**ZNCV**<br>**after**|**R1**|**R2**|**R3**|**R4**|**R5**|
|---|---|---|---|---|---|---|---|---|---|---|
|1|000|120D|`LDI R1,0xd`|R1←0x0D|`0000`|13|0|0|0|0|
|2|001|1407|`LDI R2,0x7`|R2←0x07|`0000`|13|7|0|0|0|
|3|002|1600|`LDI R3,0x0`|R3←0x00|`0000`|13|7|0|0|0|
|4|003|1801|`LDI R4,0x1`|R4←0x01|`0000`|13|7|0|1|0|
|5|004|1A00|`LDI R5,0x0`|R5←0x00|`0000`|13|7|0|1|0|
|6|005|B0A8|`CMP R2,R5`|–|`0010`|13|7|0|1|0|
|7|006|D00A|`BEQ 0x00a`|–|`0010`|13|7|0|1|0|
|8|007|46C8|`ADD`<br>`R3,R3,R1`|R3←0x0D|`0000`|13|7|13|1|0|
|9|008|54A0|`SUB`<br>`R2,R2,R4`|R2←0x06|`0010`|13|6|13|1|0|
|10|009|C004|`JMP 0x004`|–|`0010`|13|6|13|1|0|
|11|004|1A00|`LDI R5,0x0`|R5←0x00|`0010`|13|6|13|1|0|
|12|005|B0A8|`CMP R2,R5`|–|`0010`|13|6|13|1|0|
|13|006|D00A|`BEQ 0x00a`|–|`0010`|13|6|13|1|0|
|14|007|46C8|`ADD`<br>`R3,R3,R1`|R3←0x1A|`0000`|13|6|26|1|0|
|15|008|54A0|`SUB`<br>`R2,R2,R4`|R2←0x05|`0010`|13|5|26|1|0|
|16|009|C004|`JMP 0x004`|–|`0010`|13|5|26|1|0|
|17|004|1A00|`LDI R5,0x0`|R5←0x00|`0010`|13|5|26|1|0|
|18|005|B0A8|`CMP R2,R5`|–|`0010`|13|5|26|1|0|
|19|006|D00A|`BEQ 0x00a`|–|`0010`|13|5|26|1|0|
|20|007|46C8|`ADD`<br>`R3,R3,R1`|R3←0x27|`0000`|13|5|39|1|0|
|21|008|54A0|`SUB`<br>`R2,R2,R4`|R2←0x04|`0010`|13|4|39|1|0|
|22|009|C004|`JMP 0x004`|–|`0010`|13|4|39|1|0|
|23|004|1A00|`LDI R5,0x0`|R5←0x00|`0010`|13|4|39|1|0|
|24|005|B0A8|`CMP R2,R5`|–|`0010`|13|4|39|1|0|
|25|006|D00A|`BEQ 0x00a`|–|`0010`|13|4|39|1|0|
|26|007|46C8|`ADD`<br>`R3,R3,R1`|R3←0x34|`0000`|13|4|52|1|0|
|27|008|54A0|`SUB`<br>`R2,R2,R4`|R2←0x03|`0010`|13|3|52|1|0|
|28|009|C004|`JMP 0x004`|–|`0010`|13|3|52|1|0|
|29|004|1A00|`LDI R5,0x0`|R5←0x00|`0010`|13|3|52|1|0|
|30|005|B0A8|`CMP R2,R5`|–|`0010`|13|3|52|1|0|
|31|006|D00A|`BEQ 0x00a`|–|`0010`|13|3|52|1|0|
|32|007|46C8|`ADD`<br>`R3,R3,R1`|R3←0x41|`0000`|13|3|65|1|0|
|33|008|54A0|`SUB`<br>`R2,R2,R4`|R2←0x02|`0010`|13|2|65|1|0|
|34|009|C004|`JMP 0x004`|–|`0010`|13|2|65|1|0|
|35|004|1A00|`LDI R5,0x0`|R5←0x00|`0010`|13|2|65|1|0|
|36|005|B0A8|`CMP R2,R5`|–|`0010`|13|2|65|1|0|
|37|006|D00A|`BEQ 0x00a`|–|`0010`|13|2|65|1|0|
|38|007|46C8|`ADD`<br>`R3,R3,R1`|R3←0x4E|`0000`|13|2|78|1|0|
|39|008|54A0|`SUB`<br>`R2,R2,R4`|R2←0x01|`0010`|13|1|78|1|0|
|40|009|C004|`JMP 0x004`|–|`0010`|13|1|78|1|0|
|41|004|1A00|`LDI R5,0x0`|R5←0x00|`0010`|13|1|78|1|0|
|42|005|B0A8|`CMP R2,R5`|–|`0010`|13|1|78|1|0|
|43|006|D00A|`BEQ 0x00a`|–|`0010`|13|1|78|1|0|
|44|007|46C8|`ADD`<br>`R3,R3,R1`|R3←0x5B|`0000`|13|1|91|1|0|
|45|008|54A0|`SUB`<br>`R2,R2,R4`|R2←0x00|`1010`|13|0|91|1|0|
|46|009|C004|`JMP 0x004`|–|`1010`|13|0|91|1|0|
|47|004|1A00|`LDI R5,0x0`|R5←0x00|`1010`|13|0|91|1|0|
|48|005|B0A8|`CMP R2,R5`|–|`1010`|13|0|91|1|0|
|49|006|D00A|`BEQ 0x00a`|–|`1010`|13|0|91|1|0|
|50|00A|E702|`OUT`<br>`0x02,R3`|–|`1010`|13|0|91|1|0|
|51|00B|F000|`HLT`|–|`1010`|13|0|91|1|0|

**How to read the loop.** Rows 5–10 are the first iteration: `LDI R5,0` → `CMP R2,R5` (7 − 0 ≠ 0, flags `0010` ) → `BEQ` not taken → `ADD R3,R3,R1` (R3 = 13) → `SUB R2,R2,R4` (R2 = 6) → `JMP LOOP` . This repeats 7 times (R3 = 13, 26, 39, 52, 65, 78, 91; R2 = 6 … 0). In the eighth pass `CMP R2,R5` finds 0 − 0 = 0 so the flags become `1010` (Z = 1, C = 1), `BEQ` is taken to `DONE` (0x00A), `OUT 0x02,R3` shows 0x5B on the LEDs and `HLT` stops the machine.

## Document 06 - The Add-On: Built-in Debugger (JTAG TAP)

Required modules, TAP, commands, two clock domains, real session, limitations

### 1. What the add-on is

The add-on is a **built-in debugger with a JTAG-style serial port** . A host (a PC with a USB-JTAG cable, or in this project a Verilog testbench) uses four wires – **TCK, TMS, TDI, TDO** – to talk to a small _Test Access Port_ (TAP) inside the chip. Through it the host can **halt** the processor, **single-step** it, **run** it, set one **breakpoint** , **read any register** , read the **PC, instruction and flags** , and read a **trace of the last 8 retired instructions** – all without changing the program and without adding anything to the normal instruction set.

It was chosen as the project's novelty feature (proposal committed on 2026-10-27, `docs/ built_in_debugger_novelty.md` ) because it is the same idea real processors use for bring-up and debugging, it has a clear hardware/verification story, and it can be switched off completely: `dsd8_cpu` (the interface the course harness binds to) ties all debug inputs to 0, and synthesis then removes the debug logic (7,850 cells instead of 8,846).

### 2. Required modules and where they are

|**#**|**Module / block**|**File**|**Role in the add-on**|
|---|---|---|---|
|1|`dsd8_debug_tap`|`rtl/dsd8_debug_tap.v`|The JTAG-style TAP: 16-<br>state FSM, 4-bit instruction<br>register, 32-bit data shift<br>register, command<br>registers; runs on**TCK**|
|2|`dsd8_debug_top`|`rtl/dsd8_debug_top.v`|System top-level that<br>connects TAP ↔ CPU ↔<br>ROM ↔ I/O bus ↔ 7-<br>segment decoder|
|3|Debug logic inside<br>`dsd8_cpu_impl`|`rtl/dsd8_cpu.v`|Two-flop synchronisers,<br>halt/step/run/breakpoint<br>control,<br>`execution_enable`<br>gating, shadow register<br>copy, 8-entry trace buffer,<br>read-back muxes; runs on<br>the**CPU clock**|
|4|`dsd8_cpu` (wrapper)|`rtl/dsd8_cpu.v`|Keeps the frozen course<br>interface and ties the<br>debug ports off|
|5|`tb_debug_tap`|`tb/tb_debug_tap.v`|Unit test of the TAP alone<br>(scans IDCODE/CONTROL,<br>checks request outputs)|
|6|`tb_debug_cpu`|`tb/tb_debug_cpu.v`|Unit test of CPU + debug<br>controls (halt, step,<br>breakpoint, register read)|
|7|Documentation|`docs/`<br>`built_in_debugger_novelty.md`|Proposal and description|
|8|Lint|`scripts/lint.sh`|Lints<br>`dsd8_debug_top` as a<br>second top-level|

Everything else (ALU, register file, control unit …) is unchanged and shared with the non-debug design.

![Figure 2.1](assets/fig-p0100-00.png)

_Figure 2.1 – The debugger in the system: the scan host talks to the TAP; the TAP drives request signals into the CPU and receives status/data back._

### 3. Two clock domains

The TAP runs on **TCK** (supplied by the host, any speed, unrelated to the CPU clock). The CPU runs on **clk** . Signals that cross from TCK to clk are therefore synchronised:

|**Crossing**|**Signals**|**Method**|
|---|---|---|
|TCK → clk|`halt_request`,<br>`step_request`,<br>`run_request`,<br>`break_enable`,<br>`break_addr[8:0]`|two flip-flops(<br>`*_meta`,<br>`*_sync`)in the<br>clk domain; step and run also keep a<br>delayed copy(<br>`*_sync_d`)for edge<br>detection|
|clk → TCK|`halted`,<br>`pc`,<br>`ir`,<br>`flags`,<br>`reg_data`,<br>`trace_data`|sampled by the TAP's<br>`CAPTURE_DR`<br>into the shift register; they are only<br>reliable while the CPU is**halted**<br>(stable values)|

**Engineering note.** The 9-bit breakpoint address and the 3-bit selector fields cross the domains bitby-bit through the same two-flop path (they are changed rarely and not while the comparator needs a consistent value, so it works in practice); a production design would add a handshake or Gray coding for multi-bit values.

### 4. The TAP in detail

**4.1 The 16-state FSM**

![Figure 4.1](assets/fig-p0102-01.png)

_Figure 4.1 – The standard IEEE 1149.1 TAP state machine as implemented_ _(_ _`next_state` is selected by TMS on every rising TCK; numbers in brackets are the state codes used in the RTL)._

###### Complete transition table (extracted directly from the RTL `next_state` logic):

|**Code**|**State**|**TMS = 0 →**|**TMS = 1 →**|
|---|---|---|---|
|0|`TEST_LOGIC_RESET`|`RUN_TEST_IDLE`|`TEST_LOGIC_RESET`|
|1|`RUN_TEST_IDLE`|`RUN_TEST_IDLE`|`SELECT_DR_SCAN`|
|2|`SELECT_DR_SCAN`|`CAPTURE_DR`|`SELECT_IR_SCAN`|
|3|`CAPTURE_DR`|`SHIFT_DR`|`EXIT1_DR`|
|4|`SHIFT_DR`|`SHIFT_DR`|`EXIT1_DR`|
|5|`EXIT1_DR`|`PAUSE_DR`|`UPDATE_DR`|
|6|`PAUSE_DR`|`PAUSE_DR`|`EXIT2_DR`|
|7|`EXIT2_DR`|`SHIFT_DR`|`UPDATE_DR`|
|8|`UPDATE_DR`|`RUN_TEST_IDLE`|`SELECT_DR_SCAN`|
|9|`SELECT_IR_SCAN`|`CAPTURE_IR`|`TEST_LOGIC_RESET`|
|10|`CAPTURE_IR`|`SHIFT_IR`|`EXIT1_IR`|
|11|`SHIFT_IR`|`SHIFT_IR`|`EXIT1_IR`|
|12|`EXIT1_IR`|`PAUSE_IR`|`UPDATE_IR`|
|13|`PAUSE_IR`|`PAUSE_IR`|`EXIT2_IR`|
|14|`EXIT2_IR`|`SHIFT_IR`|`UPDATE_IR`|
|15|`UPDATE_IR`|`RUN_TEST_IDLE`|`SELECT_DR_SCAN`|

The FSM has two similar branches: the **DR branch** (Capture-DR → Shift-DR → Exit1 → Update-DR) moves data registers, the **IR branch** does the same for the 4-bit instruction register. Holding **TMS = 1 for five or more TCKs always reaches Test-Logic-Reset** , whatever the starting state.

**4.2 Instruction register and data registers**

![Figure 4.2](assets/fig-p0104-01.png)

_Figure 4.2 – IR codes and the layout of each 32-bit scan._

|**IR code**|**Name**|**Access**|**Content / effect**|
|---|---|---|---|
|`0001`|IDCODE|read|`0x44534438` = ASCII<br>"DSD8". Also the value of<br>the IR after reset.|
|`0010`|CONTROL|write (read shows the<br>current settings)|cmd [1:0]; breakpoint<br>enable [2]; breakpoint<br>address [11:3]; register<br>index [14:12]; trace index<br>[17:15]|
|`0011`|STATUS|read|`{00, halted, flags[3:0],`<br>`pc[8:0], ir[15:0]}`|
|`0100`|REG_READ|read|`{24'b0, R[reg index]}` –<br>the register chosen in the<br>last CONTROL write|
|`0101`|TRACE_READ|read|`{000, pc[8:0], ir[15:0],`<br>`flags[3:0]}` of the retired<br>instruction selected by the<br>trace index (0 = newest,<br>up to 7)|
|other|–|read|captures<br>`0x00000000`|

How a scan works: (1) walk to Shift-IR, shift the 4-bit instruction in, Update-IR; (2) walk to Shift-DR – on Capture-DR the register selected by the IR is copied into `dr_shift` , during Shift-DR it moves out on TDO (LSB first) while new bits enter from TDI; (3) on Update-DR, **only if the IR is CONTROL** , the shifted-in word is applied to the command registers. Reading and writing therefore happen in the _same_ scan.

### 5. Control commands of the debugger (summary)

The command field `cmd` = CONTROL bits [1:0]:

|**cmd**|**Meaning**|**Effect on the request**<br>**registers (TAP)**|**Effect in the CPU**|
|---|---|---|---|
|`00`|no command|nothing changes (but<br>selects/breakpoint fields<br>are updated)|–|
|`01`|**HALT**|`halt_request ← 1`,<br>`run_request ← 0`|after 3 CPU clocks<br>`debug_stopped = 1`:CPU<br>frozen|
|`10`|**STEP**|`halt_request ← 0`,<br>`step_request ←`<br>`~step_request` (toggle),<br>`run_request ← 0`|exactly one instruction<br>executes, then CPU stops<br>again|
|`11`|**RUN**|`halt_request ← 0`,<br>`run_request ← 1`|rising edge of<br>`run_request`<br>clears<br>`debug_stopped`;CPU<br>runs until HLT, a halt<br>command or a breakpoint|

The full command reference with signal-level detail is Document 07.

### 6. The debug logic in the CPU – how it works

**Gating.** `execution_enable = rst_n & !debug_stopped & !breakpoint_hit` . It gates `pc_en` , `rf_we` , `mem_we` , `io_rd` , `io_wr` , the I/O-ready input and the `retire` pulse. In addition the opcode given to the control unit is forced to NOP while stopped ( `cu_opcode = run_allowed ? opcode : 0` ) , so a stopped CPU cannot even start an I/O wait or enter STOPPED.

**Priority in the control block** (one `if / else if` chain): `halt_sync` (stop, clear `step_active` ) **>** step edge ( `step_sync != step_sync_d` : run for one instruction) **>** run edge ( `run_sync & !run_sync_d` : run freely) **>** `breakpoint_hit` (stop). In parallel: _if_ _`retire` while_ _`step_active` → stop again_ , and the `breakpoint_skip` flag is set when execution is resumed and cleared once an instruction has retired or the PC has moved away from the breakpoint address.

**Breakpoint.** `breakpoint_hit = break_enable_sync & (imem_addr == break_addr_sync) & !breakpoint_skip & !cu_halted` . It acts on the _fetch address_ , therefore the CPU stops **before** the instruction at that address is executed. `breakpoint_skip` makes a resume from a breakpoint possible: without it the comparator would fire again immediately.

**Observation.** `debug_pc = imem_addr` , `debug_ir = imem_data` , `debug_flags = flags` are live. Because the real register file has only the two CPU read ports, the debugger keeps a **shadow copy** `debug_registers[0..7]` that is updated on every retire with `rf_we` ; `REG_READ` reads this shadow through `debug_reg_addr` . An 8-entry **circular trace buffer** stores `{pc, ir, flags}` at every retire; `trace_read_addr = write_ptr − 1 − trace_index` returns the newest entry for index 0.

### 7. Real debug session (simulation log)

The following session was run on the RTL of `dsd8_debug_top` with a small endless counting program ( `debug_demo.asm` ) so that the CPU is busy while the debugger works. TCK is 4× slower than the CPU clock. The testbench ( `tb_debug_session.v` ) drives only the four TAP pins and prints what it reads back.

```
LDI R1,0 / LDI R2,1 / LOOP: ADD R1,R1,R2 / JMP LOOP        (addresses 0,1,2,3)
```

```
T=2280000  IDCODE   = 44534438  (expect 44534438)
T=4160000  CONTROL  cmd=01 bpen=0 bp=000 reg=1 trace=0  (HALT)
T=6040000  STATUS   halted=1 flags(ZNCV)=0100 pc=003 ir=c002   cpu.halted_pin=1  (after HALT)
T=7920000  CONTROL  cmd=00 bpen=0 bp=000 reg=1 trace=0  (select R1)
T=9800000  REG_READ  value=ca  (R1 after halt)
T=11875000  STATUS   halted=1 flags(ZNCV)=0100 pc=003 ir=c002   cpu.halted_pin=1  (still halted (stable))
T=13755000  REG_READ  value=ca  (R1 unchanged while halted)
T=15635000  CONTROL  cmd=10 bpen=0 bp=000 reg=1 trace=0  (SINGLE-STEP #1)
T=17515000  STATUS   halted=1 flags(ZNCV)=0100 pc=002 ir=4250   cpu.halted_pin=1  (after step 1)
T=19395000  REG_READ  value=ca  (R1 after step 1)
T=21275000  CONTROL  cmd=10 bpen=0 bp=000 reg=1 trace=0  (SINGLE-STEP #2)
T=23155000  STATUS   halted=1 flags(ZNCV)=0100 pc=003 ir=c002   cpu.halted_pin=1  (after step 2)
T=25035000  CONTROL  cmd=10 bpen=0 bp=000 reg=1 trace=0  (SINGLE-STEP #3)
T=26915000  STATUS   halted=1 flags(ZNCV)=0100 pc=002 ir=4250   cpu.halted_pin=1  (after step 3)
T=28795000  REG_READ  value=cb  (R1 after step 3)
T=30675000  CONTROL  cmd=11 bpen=1 bp=002 reg=1 trace=0  (RUN with breakpoint @002)
T=32845000  STATUS   halted=1 flags(ZNCV)=0100 pc=002 ir=4250   cpu.halted_pin=1  (after RUN: expect stop
at bp 002)
T=34725000  REG_READ  value=cc  (R1 at breakpoint)
T=36605000  CONTROL  cmd=11 bpen=1 bp=002 reg=1 trace=0  (RUN again (resume attempt #1))
T=38775000  STATUS   halted=1 flags(ZNCV)=0100 pc=002 ir=4250   cpu.halted_pin=1  (after 2nd RUN)
T=40655000  CONTROL  cmd=10 bpen=1 bp=002 reg=1 trace=0  (STEP over breakpoint)
T=42535000  STATUS   halted=1 flags(ZNCV)=0100 pc=003 ir=c002   cpu.halted_pin=1  (after step over bp)
T=44415000  CONTROL  cmd=11 bpen=0 bp=000 reg=1 trace=0  (RUN, breakpoint disabled)
T=46585000  STATUS   halted=0 flags(ZNCV)=0100 pc=002 ir=4250   cpu.halted_pin=0  (running freely (value
changes))
```

```
T=48465000  CONTROL  cmd=01 bpen=0 bp=000 reg=1 trace=0  (HALT again)
T=50345000  STATUS   halted=1 flags(ZNCV)=0100 pc=002 ir=4250   cpu.halted_pin=1  (halted)
T=54105000  TRACE_READ idx=0  pc=003 ir=c002 flags=0100
T=57865000  TRACE_READ idx=1  pc=002 ir=4250 flags=0100
T=61625000  TRACE_READ idx=2  pc=003 ir=c002 flags=0100
T=65385000  TRACE_READ idx=3  pc=002 ir=4250 flags=0100
T=69145000  TRACE_READ idx=7  pc=002 ir=4250 flags=0100
```

**Reading the log.** `IDCODE = 44534438` confirms the TAP. After **HALT** the status shows `halted=1` , PC = 003 and `IR = C002` (the `JMP LOOP` ) ; R1 does not change while halted ( `CA` in both reads). Three **single-steps** execute `JMP` (PC 003 → 002), `ADD` (002 → 003) and `JMP` again: R1 is still `CA` after step 1 and is `CB` after step 3, i.e. the `ADD` of step 2 incremented it by exactly one. A breakpoint at 0x002 with RUN stops the CPU at PC = 002 with R1 = `CC` ; the `ADD` at 002 has **not** been executed (it is the instruction the CPU stopped _in front of_ ). A second RUN changes nothing (see limitation L1). One **STEP** moves past the breakpoint (PC = 003, the `ADD` has now executed); RUN with the breakpoint disabled lets the program run freely (the status read while running shows `halted=0` ) ; the following HALT stops it again. Finally **TRACE_READ** returns the last retired instructions, newest first: index 0 = `JMP` at 003, index 1 = `ADD` at 002, index 2 = `JMP` at 003, index 3 = `ADD` at 002 – the loop, with the flags after each instruction.

![Figure 7.1](assets/fig-p0108-00.png)

_Figure 7.1 – The halt as seen inside the CPU (see Document 03 for step, breakpoint and TAP waveforms)._

### 8. Known behaviours and limitations (found by simulation)

**L1 – a second RUN does not resume after a breakpoint.** `run_request` is _edge_ -detected inside the CPU. After the first RUN the TAP keeps `run_request = 1` . When the CPU then stops at a breakpoint, issuing `RUN` again writes 1 over 1 – there is no new rising edge – so the CPU **stays stopped** (verified in the session above: "RUN again (resume attempt)" left PC at 002). To continue after a breakpoint: issue **STEP** (which clears `run_request` ) or **HALT** , and _then_ **RUN** . This is how the real session continued.

**L2 – the TAP needs TCK clock edges while** **`rst_n` is low.** The TAP registers are reset _synchronously on TCK_ . If the system reset is applied without any TCK pulses, `halt_request` , `step_request` … stay undefined ( `X` ) in simulation and, through `execution_enable` , the CPU can get stuck (observed: the CPU stalled at PC = 2 in the first attempt of my session). `tb_debug_tap` and the session testbench therefore pulse TCK during reset. On an FPGA with default flip-flop power-up values of 0 this does not occur.

|**#**|**Behaviour**|**Consequence**|
|---|---|---|
|L3|Test-Logic-Reset (TMS = 1 × 5) resets<br>the TAP_state_but**not**<br>`current_ir` or<br>the request registers; only<br>`rst_n`<br>does|After a TMS reset the previous IR may<br>still be selected; load IR explicitly|
|L4|Unknown IR codes are not a 1-bit<br>BYPASS: they capture 32 zero bits|A chain with other TAPs would not<br>work; fine for a single-TAP system|
|L5|Only**one**breakpoint|Use single-step for finer control|
|L6|STATUS/REG/TRACE data are only<br>consistent while the CPU is halted|Halt first, then read|
|L7|A halt takes 3 CPU clocks; the<br>instruction in flight completes|The reported PC can be 1–2<br>instructions after the moment of the<br>request|
|L8|`HLT` is not resumable by the<br>debugger (FSM STOPPED is left only<br>by reset)|A stopped program must be reset|
|L9|Debug features use extra flip-flops:<br>+330 FF and +666 gates in the CPU,<br>+352 cells in the TAP|≈ 1,350 cells; removed automatically<br>by<br>`dsd8_cpu`|

### 9. How the add-on was verified

- `tb_debug_tap` – scans IDCODE and CONTROL through the TAP pins and checks that the request outputs (halt, step, run, breakpoint fields) take the commanded values.

- `tb_debug_cpu` – drives the debug inputs of `dsd8_cpu_impl` directly: halt at start, single steps, breakpoint stop, step over the breakpoint, shadow register read-back.

- End-to-end session (this document, §7) – through the real TAP pins, including REG_READ, STATUS and TRACE_READ.

- Mutation test (Document 09): all five injected debugger-related bugs (wrong IDCODE, inverted halted bit, step that never re-halts, breakpoint without the skip flag, retire flags reported before instead of after the instruction) were caught.

- Lint: `dsd8_debug_top` is a lint top-level and is clean under `verilator -Wall` .

-

## Document 07 - Control Signals and Commands

Hardware control signals, control matrix, FSM, equations, debugger commands, device commands

### 1. What "control commands" means in this

### project

The word is used at three levels. This document covers all three so nothing is ambiguous:

|**Level**|**Who gives the command**|**Who obeys**|**Section**|
|---|---|---|---|
|**A. Hardware control**<br>**signals**|the<br>`control_unit`<br>(decoding each instruction)|register file, memory, flags,<br>PC, I/O bus, write-back mux|§2–§7|
|**B. Debugger commands**|an external host through<br>the JTAG TAP (CONTROL<br>register)|the CPU's debug logic|§8|
|**C. Commands by**<br>**software to devices and**<br>**tools**|the program(<br>`OUT` to a<br>port) and the developer<br>(assembler / make<br>commands)|peripherals, build scripts|§9|

### 2. The hardware control signals (level A)

The control unit produces ten control outputs. In the diagram they are the red dashed wires.

|**Signal**|**Width**|**Goes to**|**When it is 1 / what it**<br>**does**|
|---|---|---|---|
|`pc_en`|1|`prog_counter`|PC may change this cycle<br>(advance or load). 0 while<br>waiting for I/O, while<br>stopped, and in the cycle in<br>which an IN/OUT is first<br>recognised.|
|`pc_load`|1|`prog_counter`|with<br>`pc_en`:load<br>`addr9`<br>instead of incrementing. 1<br>for JMP and for a**taken**<br>branch.|
|`rf_we`|1|`register_file`|write<br>`rf_wdata` into<br>register<br>`rd` at the clock<br>edge (LDI, LD, ALU group,<br>completed IN). The CPU<br>additionally masks it for<br>OUT and when execution is<br>disabled.|
|`mem_we`|1|`data_memory`|write<br>`rd2` to<br>`DMEM[rd1]` (ST<br>only).|
|`flags_we`|1|`flags_reg`|store the ALU flags (ADD,<br>SUB, AND, OR, XOR, SHL,<br>SHR, CMP).|
|`wb_sel`|2|write-back mux|00 = ALU result, 01 = data-<br>memory read, 10 =<br>`imm8`,<br>11 =<br>`io_rdata`.|
|`io_rd`,<br>`io_wr`|1 + 1|`io_bus`|I/O request, asserted<br>during IO_WAIT. Both are 1;<br>the CPU keeps only the one<br>that matches the<br>instruction direction<br>(<br>`io_dir`).|
|`halted`|1|top level, debugger|FSM is in STOPPED.|
|`retire`|1|trace logic, harness,<br>debugger|one-cycle pulse when an<br>instruction completes.|

Inputs to the control unit: `opcode[3:0]` , `cond[2:0]` , `flags[3:0]` , `io_ready` , `clk` , `rst_n` .

Two other selects live in `dsd8_cpu_impl` , not in the control unit: the **ra2 mux** ( `ra2 = rd` for ST and IN/OUT, else `rs2` ) and the **I/O direction mask** ( `io_dir` = instruction bit 8).

### 3. The control matrix (what each opcode commands)

`1` = asserted. This is the table verified against the RTL (Document 04 §8; 16,512 exhaustive checks).

|**Opcode**|**Instruction**|**pc_en**|**pc_load**|**rf_we**|**mem_we**|**flags_we**|**wb_**|**sel**|**retire**|**Next**<br>**state**|
|---|---|---|---|---|---|---|---|---|---|---|
|0x0|NOP|1|0|0|0|0|–||1|RUN|
|0x1|LDI|1|0|**1**|0|0|**10**||1|RUN|
|0x2|LD|1|0|**1**|0|0|**01**||1|RUN|
|0x3|ST|1|0|0|**1**|0|–||1|RUN|
|0x4–0xA|ADD SUB<br>AND OR<br>XOR SHL<br>SHR|1|0|**1**|0|**1**|00||1|RUN|
|0xB|CMP|1|0|0|0|**1**|–||1|RUN|
|0xC|JMP|1|**1**|0|0|0|–||1|RUN|
|0xD|Bcc|1|**taken?**|0|0|0|–||1|RUN|
|0xE|IN / OUT<br>(first cycle)|**0**|0|0|0|0|–||**0**|**IO_WAIT**|
|0xF|HLT|1|0|0|0|0|–||1|**STOPPED**|
|**FSM state**|<br>**io_ready**|**pc_en**|**r**|**f_we**|**io_rd /**<br>**io_wr**|**wb_sel**||**retir**|**e**|**Next state**|
|IO_WAIT|0|0|0||1 / 1|00||0||IO_WAIT|
|IO_WAIT|1|1|1<br>f|(masked<br>or OUT)|1 / 1|**11**||1||RUN|
|STOPPED|x|0|0||0 / 0|–||0||STOPPED|

#### 4. The control unit as a finite-state machine

![Figure 4.1](assets/fig-p0115-01.png)

_Figure 4.1 – The three-state control FSM_ _(_ _`state` is a 2-bit register; Yosys re-encodes it one-hot with 3 flip-flops). State code 11 is unreachable but is mapped to STOPPED for safety._

|**From**|**Condition**|**To**|**Notes**|
|---|---|---|---|
|(reset)|`rst_n = 0`|RUN|synchronous|
|RUN|opcode ≠ 0xE and ≠ 0xF|RUN|the normal one-cycle<br>instruction|
|RUN|opcode = 0xE|IO_WAIT|IN/OUT is not retired yet|
|RUN|opcode = 0xF|STOPPED|HLT retires first|
|IO_WAIT|`io_ready = 0`|IO_WAIT|request held, PC frozen|
|IO_WAIT|`io_ready = 1`|RUN|instruction retires|
|STOPPED, 11|any|STOPPED|only reset leaves it|

##### 4.1 Boolean equations

With `run` = (state = RUN), `iow` = (state = IO_WAIT), `op3..op0` the opcode bits, `rdy` = `io_ready` . (Verified against the RTL: first with a case-by-case model over all 16,512 input combinations, then the simplified forms by truth table.)

```
isE   = op3 & op2 & op1 & ~op0         (0xE  IN/OUT)
isB   = op3 & ~op2 & op1 & op0         (0xB  CMP)
isLDI = ~op3 & ~op2 & ~op1 & op0       (0x1)      isLD = ~op3 & ~op2 & op1 & ~op0 (0x2)
isST  = ~op3 & ~op2 & op1 & op0        (0x3)
alu_range = op3 XOR op2                (true exactly for opcodes 0x4..0xB)
pc_en     = run & ~isE        |  iow & rdy
retire    = run & ~isE        |  iow & rdy
rf_we     = run & (isLDI | isLD | (alu_range & ~isB))  |  iow & rdy
mem_we    = run & isST
flags_we  = run & alu_range
pc_load   = run & ( (op3&op2&~op1&~op0)                 -- JMP (0xC)
                  | (op3&op2&~op1&op0 & branch_taken) ) -- Bcc (0xD)
wb_sel[1] = run & isLDI  |  iow & rdy
wb_sel[0] = run & isLD   |  iow & rdy
io_rd = io_wr = iow
halted = (state == STOPPED)
branch_taken = flag[ cond[2:1] ]  XOR  cond[0]      with  flag[0..3] = {Z, C, N, V}
next_state:  RUN->IO_WAIT if isE;  RUN->STOPPED if opcode=0xF;  IO_WAIT->RUN if rdy;  else hold
```

The elegant trick: **`alu_range = op3 XOR op2`** is 1 for opcodes 4–7 (0,1) and 8–B (1,0) and 0 for 0–3 and C– F, so the whole "this instruction sets the flags" decision costs one XOR gate.

### 5. Branch commands

`cond` (instruction bits 11:9) selects the flag; its least-significant bit inverts the test:

|**cond**|**cond[2:1] picks**|**cond[0]**|**Mnemonic**|**Taken when**|
|---|---|---|---|---|
|000|Z|0|BEQ|Z = 1|
|001|Z|1|BNE|Z = 0|
|010|C|0|BCS|C = 1|
|011|C|1|BCC|C = 0|
|100|N|0|BMI|N = 1|
|101|N|1|BPL|N = 0|
|110|V|0|BVS|V = 1|
|111|V|1|BVC|V = 0|

### 6. ALU command

There is no separate ALU control encoding: the **instruction opcode itself is the ALU command** ( `op = opcode` ) . Opcodes 0x4–0xB select ADD, SUB, AND, OR, XOR, SHL, SHR, CMP; every other value makes the ALU output 0 with all flags 0 except Z. (Table in Document 01 §4.5.)

### 7. How the debugger overrides the control unit

When the debugger has stopped the CPU the following _override_ is applied between decoder and control unit (Document 06 §6):

|**Signal**|**Normal**|**While stopped / at a breakpoint**|
|---|---|---|
|opcode seen by the control unit|`opcode`|forced to<br>`0x0` (NOP) so the FSM<br>cannot change state|
|`pc_en`|control unit value|AND<br>`execution_enable` → 0|
|`rf_we`,<br>`mem_we`|control unit value|AND<br>`execution_enable` → 0|
|`io_rd`,<br>`io_wr`|control unit value|AND<br>`execution_enable` → 0|
|`io_ready` seen by the control unit|bus value|AND<br>`execution_enable` → 0|
|`retire`|control unit value|AND<br>`execution_enable` → 0|

### 8. Debugger commands (level B)

All commands are written with the **CONTROL** data register (IR = 2). The 32-bit word:

|**Bits**|**Field**|**Meaning**|
|---|---|---|
|31:18|–|0|
|17:15|trace index|which of the last 8 retired<br>instructions TRACE_READ returns (0<br>= newest)|
|14:12|register index|which register REG_READ returns|
|11:3|breakpoint address|9-bit PC value|
|2|breakpoint enable|1 = comparator armed|
|1:0|`cmd`|00 none · 01 HALT · 10 STEP · 11 RUN|

The command takes effect at **Update-DR** . The select fields and the breakpoint fields are applied _every_ time CONTROL is written (including cmd = 00), so a CONTROL write always re-sends the whole configuration.

Ready-made words (register index 1 unless stated):

|**Purpose**|**CONTROL word**|
|---|---|
|HALT (select R1)|`0x00001001`|
|Select R5 for REG_READ, no run-state change|`0x00005000`|
|Select trace entry 3|`0x00018000`|
|STEP|`0x00001002`|
|RUN, no breakpoint|`0x00001003`|
|RUN with breakpoint at 0x002|`0x00001017`|
|RUN with breakpoint at 0x00A|`0x00001057`|
|Arm breakpoint at 0x1FF, no run command|`0x00001FFC`|
|Disable breakpoint, stay as is|`0x00001000`|

The other IR codes are **reads** : 1 = IDCODE, 3 = STATUS, 4 = REG_READ, 5 = TRACE_READ (layouts in Document 06, Figure 4.2).

###### Recommended command sequences

|**Goal**|**Sequence**|
|---|---|
|Stop and inspect|HALT → STATUS → (CONTROL select Rn → REG_READ) × n|
|Run to a point|HALT → CONTROL (bp enable, address, cmd = RUN) →<br>wait → STATUS|
|Continue after a breakpoint|**STEP**(or HALT) → then RUN (a plain second RUN does not<br>resume; limitation L1)|
|Execute N instructions|N × STEP|
|See what just happened|HALT → TRACE_READ with index 0,1,2 … 7|
|Recover a stopped program|only<br>`rst_n` restarts a program that executed HLT|

### 9. Commands to peripherals and to the tools (level C)

**Peripheral commands, issued by the program with** **`OUT` :**

|**Port**|**Command**|**Effect**|
|---|---|---|
|0x02|`OUT 0x02, Rn`|LED register ← Rn|
|0x10|`OUT 0x10, Rn`|seven-segment value ← Rn (low<br>nibble decoded)|
|0x11|`OUT 0x11, Rn`|seven-segment digit enable ← Rn<br>(low 4 bits; active-low<br>`an` pins)|
|0x20|`OUT 0x20, Rn`|UART transmit (model)|
|0x31|`OUT 0x31, Rn`|timer control: bit 0 = enable<br>counting, bit 1 = clear count; the<br>count is read with<br>`IN Rn, 0x30`|
|0x40|`OUT 0x40, Rn` /<br>`IN Rn, 0x40`|SLOW_ECHO store / read (stalls 0–7<br>extra cycles)|

**Tool commands:** see the table of `make` targets and script options in Document 05 §5.1.

## Document 08 - Testbenches and Test-Bench Performance

Strategy, unit tests, conformance, coverage, mutation score, extra tests

### 1. Verification strategy

A processor can be wrong in many ways at once, so the project checks it in **independent layers** , each able to catch what the others cannot:

|**Layer**|**What is compared**|**Tool / file**|**Result**|
|---|---|---|---|
|1. Lint|coding errors, width<br>mismatches, latches|`verilator --lint-only -`<br>`Wall`(<br>`scripts/lint.sh`)|clean for<br>`dsd8_top` and<br>`dsd8_debug_top`|
|2. Unit testbenches|one block at a time against<br>an expected value|`tb_alu_example`,<br>`tb_io_stall`,<br>`tb_debug_tap`,<br>`tb_debug_cpu`|**4 / 4 PASS**|
|3. Conformance (system<br>level)|RTL trace**==**golden-model<br>trace, every retired<br>instruction|`scripts/`<br>`run_conformance.py`,12<br>programs|**12 / 12 PASS**|
|4. Second simulator|the same 12 programs on<br>Verilator instead of Icarus|this report|**12 / 12 identical traces**|
|5. Gate-level simulation|the synthesised netlist<br>reproduces the RTL|Yosys + Icarus (Document<br>10)|**12 / 12 identical traces**|
|6. Exhaustive control-unit<br>check|independent Boolean<br>model vs RTL, all input<br>combinations|`tb_char_ctrl.v` (this<br>report)|16,512 / 16,512|
|7. Test-suite quality|do the tests notice injected<br>bugs?|mutation study (Document<br>09)|26 / 28 caught, 28 / 28 with<br>two extra tests|
|8. Coverage|which RTL lines/toggles did<br>the tests exercise|Verilator coverage|93.9 % of points|

### 2. The golden-model method

`tools/dsd8sim.py` is an independent software description of the instruction set. For every program it produces a **golden trace** ; the RTL simulation produces a **DUT trace** through the retire interface. The two files must be _identical_ , line by line. One line is written per retired instruction with ten fields:

|**Field**|**Meaning**|
|---|---|
|`seq`|4-digit instruction number (1, 2, 3 …)|
|`pc`|address of the instruction|
|`ir`|the 16-bit instruction word|
|`rf_we`,<br>`rf_addr`,<br>`rf_data`|register write: 1/0, register number, value|
|`mem_we`,<br>`mem_addr`,<br>`mem_data`|data-memory write: 1/0, address, value|
|`flags`|`ZNCV` **after**the instruction|

Why this is strong: _any_ wrong instruction effect shows up in the very first line where it matters, and the first differing line (printed by the runner) points at the faulty instruction. Why it is limited: the trace says **nothing about time** (cycle counts, stalls) and nothing directly about the **data sent by OUT** or the state of the LED/seven-segment registers. (OUT data is only checked _indirectly_ : an `OUT` to SLOW_ECHO followed by an `IN` brings the byte back into a register – that is how bug M24 was caught – but a wrong

byte sent to the LEDs would go unnoticed.) Timing and the handshake are covered only by `tb_io_stall` and by the extra protocol test (§6).

### 3. The unit testbenches

All four print `TESTBENCH: PASS` / `TESTBENCH: FAIL (n errors)` , which `scripts/run_unit_tests.py` reads.

|**Testbench**|**Device under**<br>**test**|**What it does**|**Checks**|**Wall time**|**Result**|
|---|---|---|---|---|---|
|`tb_alu_example`|`alu`|directed corner<br>cases plus**8**<br>**operations ×**<br>**10,000 pseudo-**<br>**random**<br>**operand pairs**;<br>for every case<br>the result**and**all<br>four flags are<br>compared with a<br>reference model<br>written inside the<br>testbench|**80,028 cases**<br>(≈ 400,000<br>compared<br>values)|0.877 s|PASS|
|`tb_io_stall`|`dsd8_cpu` with a<br>testbench-<br>controlled I/O<br>side|issues<br>`OUT` and<br>`IN` while<br>`io_ready` is held<br>low for several<br>cycles: request<br>fields (PC, port,<br>data) must stay<br>stable, the<br>instruction must<br>not retire until<br>ready, must<br>retire**exactly**<br>**once**, must<br>advance the PC,<br>`IN` must deliver<br>the right data;<br>finally HLT and<br>the total retire<br>count|6 distinct checks|0.006 s|PASS|
|`tb_debug_tap`|`dsd8_debug_tap`|scans IDCODE,<br>writes CONTROL,<br>checks the<br>decoded HALT/<br>STEP/RUN<br>requests,<br>breakpoint fields,<br>then reads<br>STATUS,<br>REG_READ and<br>TRACE_READ<br>from a testbench<br>model of the CPU|7 checks|0.005 s|PASS|
|`tb_debug_cpu`|`dsd8_cpu_impl`|halt at start, two<br>single steps,<br>breakpoint stop,<br>trace buffer<br>entry, step over<br>breakpoint|6 checks|0.006 s|PASS (Icarus) –<br>see finding F3|

(Wall time = best of three `vvp` runs on the machine used for this report; the simulated time of `tb_alu_example` is 80 µs.)

### 4. The 12 conformance programs

|**Program**|**What it exercises**|**Instructions**|**Cycles**|
|---|---|---|---|
|`case03_arithmetic_edges`|ADD/SUB carry, overflow<br>and zero corner cases<br>(0xFF+1, 0x7F+1, 0x80-1<br>…)|11|11|
|`case04_branch_conditions`|all eight branch conditions,<br>taken and not taken|28|28|
|`case05_shifts_and_cmp`|SHL/SHR carry-out and<br>CMP flag results|10|10|
|`case06_memory_roundtrip`|ST/LD round trip incl.<br>address 0xFF and data<br>0xA5|11|11|
|`case07_zero_memory`|a never-written location<br>reads 0x00; checks data-<br>memory initialisation|5|5|
|`case08_io_and_registers`|IN switches/buttons, OUT<br>LEDs, writes/reads of all<br>registers|12|17|
|`case09_io_wait`|IN/OUT to SLOW_ECHO<br>(stalls of different length),<br>then XOR and HLT|5|18|
|`case10_unmapped_io`|IN/OUT to unmapped ports:<br>reads 0, writes ignored, no<br>stall|6|8|
|`case11_flags_preserved`|LDI/LD/ST/IN/OUT/branches<br>must NOT change the flags|13|14|
|`case12_jump_and_logic`|JMP, AND/OR/XOR and the<br>MOV/NOT pseudo-<br>instructions|10|10|
|`sample01_multiply`|13 x 7 by repeated addition<br>(given sample)|51|52|
|`sample02_popcount`|population count by<br>shifting (given sample)|44|45|

Two programs ( `sample01_multiply` , `sample02_popcount` ) were given; the ten `case03…case12` programs were added by the team. Between them they use **every opcode** , both outcomes of **every branch condition** , the I/O instructions on board ports, an unmapped port and a stalling peripheral, and memory addresses 0x00 and 0xFF.

_Important scope note from_ _`WORK_LOG.md` :_ these are the **local** regression programs. Passing them is necessary but is not the same as passing the course's official hidden suite.

### 5. Performance of the test bench

##### 5.1 Speed

|**Activity**|**Time**|
|---|---|
|Lint (both tops)|0.2 s|
|All four unit tests (compile + run, via<br>`make test`)|1.0 s|
|Whole conformance flow: assemble + golden model +|1.0 s|
|compile + simulate + compare, 12 programs||
|`make all` (lint + unit + conformance)|about 2–3 s|

The whole verification loop runs in a few seconds, which is why it can sit in a `pre-push` hook and in CI without annoying anybody. The conformance programs are short (5–51 instructions), so the time is dominated by compilation, not simulation.

##### 5.2 Code coverage

Measured with Verilator `--coverage` (line **and** toggle points) over all 12 conformance programs and the four unit testbenches:

|**File**|**Coverage points**|**Hit by**<br>**conformance only**|**Hit by all tests**|**Percentage (all**<br>**tests)**|
|---|---|---|---|---|
|`alu.v`|41|41|41|100.0%|
|`control_unit.v`|80|80|80|100.0%|
|`data_memory.v`|10|10|10|100.0%|
|`dsd8_cpu.v`|176|132|165|93.8%|
|`dsd8_debug_tap.v`|90|0|78|86.7%|
|`flags_reg.v`|10|10|10|100.0%|
|`instr_decoder.v`|10|10|10|100.0%|
|`io_bus.v`|32|27|27|84.4%|
|`prog_counter.v`|12|11|11|91.7%|
|`register_file.v`|16|16|16|100.0%|
|**Total**|**477**|**337**|**448**|**93.9%**|

How to read it: **ALU, control unit, register file, flag register, data memory and decoder reach 100 %** (every statement and every signal bit has toggled). The remaining 29 points are _specific and explainable_ :

- `prog_counter` / `dsd8_cpu` ( `imem_addr` , `retire_pc` ) : the **upper PC bits never toggle** – every program is shorter than 256 words, so address bit 8 is never 1. This is exactly the blind spot that let the "target truncated to 8 bits" bug (M14) survive.

- `dsd8_cpu` debug ports: the upper bits of the breakpoint address, register index and trace index are never exercised.

- `dsd8_debug_tap` : the **Pause-DR / Exit2-DR / Pause-IR / Exit2-IR states** are never visited, and the "unknown IR code" branches are never used.

- `io_bus` : board-pin bits of `switches` , `buttons` , `leds` , `seg_value` , `seg_enable` never all toggle (the harness drives constants on the board side).

##### 5.3 Fault-detection ability (mutation score)

28 realistic bugs were injected one at a time (ALU flag errors, wrong control signals, decoder slicing, memory initialisation, I/O handshake, debugger bugs …); each bug counts as _detected_ if at least one test fails. Full list and discussion: Document 09.

|**Test set**|**Bugs detected**|**Score**|
|---|---|---|
|Original tests only|26 / 28|**92.9 %**|
|+ the two extra tests of §6|28 / 28|**100 %**|

Which test catches what (red = the test fails, i.e. it noticed the bug):

###### ::: wide tall

![Figure](assets/fig-p0125-10.png)

_Figure 5.1 – Mutation matrix: rows = injected bugs, columns = tests. A column with many red cells is a broad test (e.g._ _`case03` ,_ _`case05` : 10 bugs each); a bug with a single red cell is only protected by one test._ :::

Observations: the conformance programs catch **22** of the 28 bugs; the **debugger bugs M20–M23 are only caught by the two debug unit tests** (the conformance harness uses `dsd8_cpu` , which has the debugger tied off), so those unit tests are essential; `tb_alu_example` catches the 6 injected ALU bugs but every one of them is _also_ caught by the directed programs, so it is a redundant (but valuable) safety net for the 80,000 operand combinations the directed programs cannot cover; 4 tests are the _only_ guard for at least one bug ( `case06` , `case07` , `tb_debug_cpu` , `tb_debug_tap` ) .

### 6. Two extra tests (delivered with this report)

The two bugs that survived are not exotic – they point at real holes in the test suite – so two small extra tests are provided in the ZIP ( `extras/` ) . Neither modifies your repository.

|**Extra test**|**File**|**Closes the hole …**|**Result on correct**<br>**RTL**|**Result on the**<br>**surviving mutant**|
|---|---|---|---|---|
|**High-address jump**|`case13_high_jump.asm`<br>(conformance<br>program: a<br>`JMP` to<br>address 0x104 across<br>260 NOPs, then<br>`LDI`,<br>`OUT`,<br>`JMP`,<br>`HLT`)|no existing program<br>uses an address ≥<br>0x100, so a 9-bit →<br>8-bit truncation of<br>`addr9` is invisible|PASS (matches<br>golden)|**FAIL**: golden expects<br>PC 0x104, mutant<br>fetches 0x004|
|**I/O protocol**<br>**monitor**|`tb_io_protocol.v`<br>(system testbench<br>with three rules<br>checked every cycle)|the conformance<br>trace has no timing,<br>so removing the<br>peripheral-ready<br>handshake is<br>invisible|PASS (2 I/O<br>instructions, 11 stall<br>cycles observed)|**FAIL**: 3 rule<br>violations on the<br>very first stalled<br>access|

The three rules of the protocol monitor: **R1** an IN/OUT to a peripheral port may only retire when the peripheral says it is ready; **R2** while a peripheral port is busy the PC must not move and nothing may retire; **R3** the `io_ready` seen by the CPU must equal the peripheral's ready.

### 7. Recommendations (what I would add before the final submission)

1. **Add** **`case13_high_jump` to** **`tests/conformance/`** and `tb_io_protocol` to the unit tests (30 seconds of work, closes both known holes).

2. **Check OUT data directly:** the trace never records the byte sent by `OUT` (only SLOW_ECHO round trips reveal it); add a check on `leds` / `seg_value` at the end of a program or compare `io_wdata` at every `OUT` retire.

3. **Cycle-count test:** assert the exact cycle counts of Document 03 (2 cycles for a board IN/OUT, `3 + d` for SLOW_ECHO).

4. **TAP states:** extend `tb_debug_tap` to pass through Pause-DR/Pause-IR and to scan an unknown IR code.

5. **Make** **`tb_debug_cpu` race-free** (finding F3 in Document 09) so it gives the same verdict in every simulator.

6. Keep the mutation list ( `mutants.py` in the ZIP): it turns "I think my tests are good" into a number.

## Document 09 - Bugs, Debugging Method and Findings

What the repo records, what the analysis found, the debugging method, 28 injected bugs, filled bug log

### 1. Read this first: what is known about your real bugs

**Your repository contains no record of the bugs you actually fixed.** `doc/bug_log_template.md` is still the blank template, `WORK_LOG.md` records only the 2026-12-01 validation (no bugs), and git history holds only the starter and the plan (the finished design is not committed on `main` ) . I therefore **did not invent a bug history** – that would be exactly the "reconstructed from memory" log your template warns against, and the _"found by"_ column is meant to be honest.

What this document gives you instead, all of it **real and reproducible** :

1. **§2** – the _recorded_ issues (from `WORK_LOG.md` , git, and the repository) and the _design issues I found while analysing and simulating your project_ (findings F1–F10), each with evidence and a fix or recommendation.

2. **§3** – how a bug is found and fixed in this project: the debugging method, with three worked examples taken from real failing traces.

3. **§4** – a catalogue of **28 realistic bugs** injected into your RTL one at a time (mutation study): what each one looks like in the test output, which test catches it, and where it points. This is the evidence for "how would we find a bug in module X".

4. **§5** – your bug-log template, filled in for the findings of this analysis, with free rows for the bugs _you_ remember.

If you tell me the real bugs you hit (module, symptom, how you found it, how long it took), I will add them to §5 in the template format.

### 2. Issues and findings

##### 2.1 Recorded in the project

|**#**|**Date**|**Issue**|**How it was**<br>**handled**|**Source**|
|---|---|---|---|---|
|R1|2026-12-01|`make all` stopped at<br>`make lint` on<br>Windows: the lint<br>script is a Unix shell<br>script and Windows<br>tried to start WSL,<br>which had no Linux<br>distribution installed|The same Verilator<br>commands were run<br>natively in<br>PowerShell; lint<br>passed. (Tooling<br>issue, not a design<br>bug.)|`WORK_LOG.md`|
|R2|stub files|Starter stubs tied<br>`io_ready` low (a CPU<br>that never completes<br>an I/O instruction)<br>and left every<br>module empty with<br>`TODO`|Replaced by the<br>implemented<br>handshake and<br>modules|git<br>`1617907` vs final<br>`rtl/`|

##### 2.2 Findings from this analysis (all verified by simulation or

##### inspection)

|**ID**|**Where**|**Finding**|**Evidence**|**Severity**|**Action**|
|---|---|---|---|---|---|
|**F1**|test suite|**The**<br>**conformance**<br>**trace is blind**<br>**to time.**<br>Removing the<br>peripheral-ready<br>handshake from<br>`io_bus` (the CPU<br>never stalls)<br>leaves all 12<br>traces identical.|mutant M15<br>survived 12/12<br>programs and 4/4<br>unit tests|Medium (a real<br>design hole<br>would pass)|Add<br>`tb_io_protocol.v`<br>(provided) – it fails on<br>M15 and passes on<br>correct RTL|
|**F2**|test suite|**No test jumps**<br>**to an address**<br>**≥ 0x100.**<br>Truncating<br>`addr9` to 8 bits<br>is invisible.|mutant M14<br>survived; coverage:<br>PC bit 8 never<br>toggles|Medium|Add<br>`case13_high_jump.asm`<br>(provided)|
|**F3**|`tb/`<br>`tb_debug_cpu.v`|**Reset-release**<br>**race in the**<br>**testbench.**The<br>test assigns<br>`rst_n = 1` in<br>the same time<br>step as the clock<br>edge the DUT<br>samples. Icarus<br>gives_retires =_<br>_2 / PC = 2_;<br>Verilator gives<br>_3 / 3_; Icarus<br>gives_3 / 3_too<br>as soon as the<br>assignment is<br>delayed by 1 ns.<br>The RTL is<br>deterministic –<br>only the<br>testbench is<br>order-dependent<br>(the supplied<br>`tb_dsd8` uses<br>the same<br>pattern,<br>harmless there).|3 runs compared<br>(see §2.3)|Low-Medium:<br>the unit test's<br>pass/fail<br>depends on the<br>simulator|Delay the release(<br>`#1`<br>`rst_n = 1`)and take<br>the expected values<br>from the race-free<br>behaviour (3 retires,<br>PC 3), or keep Icarus<br>only|
|**F4**|`dsd8_debug_tap`|**TAP registers**<br>**need TCK**<br>**edges during**<br>**reset.**Without<br>them the<br>request registers<br>are<br>`X`and the<br>CPU stalls.|observed in the first<br>run of the debug<br>session (CPU stuck<br>at PC = 2)|Low (FPGA<br>power-up<br>values hide it)|Pulse TCK during<br>reset; or give the<br>request registers an<br>asynchronous reset /<br>initial value|
|**F5**|`dsd8_cpu` debug|**A second RUN**<br>**does not**<br>**resume from a**<br>**breakpoint**<br>(RUN is edge-<br>detected).|debug session log<br>(Document 06 §7)|Low<br>(documented<br>sequence:<br>STEP then<br>RUN)|Document it; or clear<br>`run_request` when a<br>breakpoint stops the<br>CPU|
|**F6**|`data_memory` +<br>synthesis|**Zero**<br>**initialisation is**<br>**an**<br>**`initial`**<br>**value, not a**<br>**reset.**A netlist<br>that does not<br>keep initial<br>values reads<br>`X`<br>from never-<br>written bytes.|gate-level<br>simulation: Yosys<br>cell netlist failed<br>`case07_zero_memory`<br>while the expression<br>netlist passed<br>(Document 10<br>§10.6)|Low in<br>simulation/<br>FPGA, relevant<br>for ASIC|Keep it (spec allows<br>initialisation) but state<br>it; or add a clear/reset<br>sweep|
|**F7**|`dsd8_cpu` debug|Multi-bit debug<br>fields<br>(breakpoint<br>address, register<br>and trace index)<br>cross from TCK<br>to the CPU clock<br>bit-by-bit<br>through two<br>flops (no<br>handshake)|inspection|Low: fields<br>change rarely<br>and the CPU is<br>halted when<br>they matter|Document it; or use a<br>handshake / Gray code|
|**F8**|`dsd8_debug_tap`|Unknown IR<br>codes capture<br>32 zero bits (not<br>a 1-bit BYPASS);<br>TMS-reset does<br>not reset<br>`current_ir`|inspection +<br>`case`<br>`"default"` branches<br>uncovered|Low (single-TAP<br>system)|Document it|
|**F9**|git|**The finished**<br>**design is not**<br>**on**<br>**`main` /**<br>**GitHub**(21<br>modified + 17<br>untracked files).|`git status`,<br>`git`<br>`log`,<br>`git rev-parse`|**High**(risk of<br>loss, and<br>grading reads a<br>tagged<br>commit)|`git add -A && git`<br>`commit && git push`<br>`&& git tag`|
|**F10**|docs|`README.md` lists<br>`.github/`,<br>`.gitig`<br>`tests/`<br>`README.md` that<br>are not in your<br>ZIP, and its<br>repository tree<br>does not<br>mention<br>`tb_debug_cpu.v`,<br>`tb_io_stall.v`|`nore`,<br>`ls`,<br>`grep`|Low|Update the README<br>tree before submission|

##### 2.3 F3 in detail – same testbench, three simulators/timings

|**Simulator**|**`rst_n = 1` released**|**Result of**<br>**`tb_debug_cpu`**|
|---|---|---|
|Icarus Verilog (project's official flow)|right at the clock edge (original text)|**PASS**(expects 2 retires, PC = 2)|
|Icarus Verilog|1 ns after the edge|FAIL: 3 retires, PC = 3|
|Verilator 5.020|original text|FAIL: 3 retires, PC = 3|
|Verilator 5.020|1 ns after the edge|FAIL: 3 retires, PC = 3 (identical to<br>Icarus with the delay)|

Interpretation: two independent simulators agree on the race-free behaviour (3 retires), which also matches the measured three-clock halt latency of the synchroniser (Document 03, Figure T8). The expected values in the original test encode one simulator's ordering of an unsynchronised assignment.

### 3. How bugs are found and fixed in this project

##### 3.1 The method

1. **Run the full set** ( `make all` ) . Lint errors first (they are cheapest), then unit tests, then conformance.

2. **Read the first failing line.** `run_conformance.py` prints the first line where the RTL trace differs from the golden trace: `line N / expected / got` . Because every instruction writes one line, _N is the instruction number_ , and the differing **field** names the symptom (register data, flags, PC of the next instruction, memory write …).

3. **Decode the instruction** (the `.lst` listing from the assembler, or `dsd8asm.py --listing` ): which opcode, which registers?

4. **Map symptom → module.** Wrong `flags` → ALU flag logic or `flags_we` ; wrong `rf_data` → ALU / writeback select / memory; wrong next `pc` → control ( `pc_load` , `branch_taken` ) or decoder `addr9` ; missing/ extra `rf_we` / `mem_we` → control unit enables; whole program ends early/late → HLT / FSM.

5. **Look at the waveform** ( `--vcd` , GTKWave) around that instruction: the control signals of Document 03 are exactly the signals to inspect.

6. **Reproduce in the smallest test** (a unit testbench or a 3-line assembly program), fix, and **re-run everything** (a fix often breaks something else).

7. **Write it in the bug log** with the real "found by" category and the time it took.

##### 3.2 Worked example A – a flag bug (mutant M02: SUB carry inverted)

Output of the conformance runner for `case03_arithmetic_edges` (real output):

```
line 7:
  expected: 0007 006 5d48 1 6 7f 0 00 00 0011
  got:      0007 006 5d48 1 6 7f 0 00 00 0001
```

_Reading it:_ instruction 7, PC 0x006, word `5D48` = `SUB R6, R5, R1` . The register result ( `7f` ) is **correct** ; only the last field, the flags, differs: expected `0011` (C = 1, V = 1), got `0001` (C = 0). So the data path is fine and the fault is in the **carry flag of SUB** – a one-line inspection of `alu.v` 's subtract branch finds `carry_r = ~extended_sum[8]` . The ALU unit test confirms it independently at the very first operand pair ( `a=05 b=03: got c=0, expected c=1` ) . Time to find: seconds; time to fix: one character.

##### 3.3 Worked example B – a control bug (mutant M08: BCS tests carry-clear)

```
line 11:
  expected: 0011 00c d80e 0 0 00 0 00 00 0100
  got:      0011 022 1eee 1 7 ee 0 00 00 0100
```

_Reading it:_ line 11 should be the instruction at PC `00C` ( `D80E` = `BMI 0x00E` ), but the DUT executed an instruction at `022` ( `1EEE` = `LDI R7,0xEE` , the failure marker of this test). So the instruction on the **previous line** (line 10, PC `00B` , word `D422` = `BCS 0x022` ) took a branch it must not take. The registers and flags in lines 1–10 are all identical, which tells you the data path is fine and the fault is in the **branch decision** : the control unit's condition mux. `cond = 010` should test `C = 1` ; the injected bug tests `C = 0` . `case04_branch_conditions` is built so that every wrong branch lands on `LDI R7,0xEE` at 0x022 – a very readable failure sign.

##### 3.4 Worked example C – a handshake bug (mutant M10: retire on every wait cycle)

```
case09_io_wait  FAIL   line 3: expected pc=002 e440 …   got pc=001 e340 …
tb_io_stall    : "OUT changed or retired before ready"
```

_Reading it:_ an `OUT` that waits several cycles produced **several retire lines** (the trace has an extra copy of `OUT` where the golden trace has the next instruction), so every later line is shifted by one. The unit test `tb_io_stall` explains it in words: the instruction retired _before_ the device was ready. Cause: `retire` was asserted on every IO_WAIT cycle instead of only when `io_ready = 1` . This is the typical "found by conformance diff, explained by a unit test" pattern: the diff tells you _where_ , the focused unit test tells you _why_ .

### 4. Catalogue of injected bugs (mutation study)

Each row is a real run: the bug was inserted into a copy of the RTL, the complete unit-test and conformance flow was run, and the first failing evidence is shown ( `cNN` = `caseNN` , `s01` = `sample01…` ) . _Evidence_ shows the first differing trace line (decoded instruction and the differing fields) or the unit test's message.

|**ID**|**Module**|**Bug**|**Class**|**Caught by**|**First evidence**|
|---|---|---|---|---|---|
|M01|`alu`|SUB overflow<br>compares result<br>sign with the<br>wrong operand|ALU flag logic|tb_alu_example,<br>case03, case04|`case03` line 7<br>(SUB R6,R5,R1):<br>flags:<br>0011→0010|
|M02|`alu`|SUB/CMP carry<br>polarity inverted<br>(borrow instead<br>of no-borrow)|ALU flag logic|tb_alu_example,<br>case03, case04,<br>case05, case07,<br>sample01,<br>sample02|`case03` line 7<br>(SUB R6,R5,R1):<br>flags:<br>0011→0001|
|M03|`alu`|ADD overflow<br>tests 'signs differ'<br>instead of 'signs<br>equal'|ALU flag logic|tb_alu_example,<br>case03, case11|`case03` line 3<br>(ADD R2,R0,R1):<br>flags:<br>1010→1011|
|M04|`alu`|SHR performs<br>arithmetic shift<br>(sign fill) instead<br>of logical|ALU function|tb_alu_example,<br>case05,<br>sample02|`case05` line 4<br>(SHR R3,R1):<br>rf_d: 40→c0,<br>flags:<br>0010→0110|
|M05|`alu`|SHL carry-out<br>taken from bit 6<br>instead of bit 7|ALU flag logic|tb_alu_example,<br>case05|`case05` line 2<br>(SHL R2,R1):<br>flags:<br>0010→0000|
|M06|`alu`|AND<br>implemented as<br>OR|ALU function|tb_alu_example,<br>case03|`case03` line 8<br>(AND R7,R0,R1):<br>rf_d: 01→ff, flags:<br>0000→0100|
|M07|`control_unit`|LD also updates<br>the flags (spec:<br>LD must<br>preserve flags)|Control (flag<br>update enable)|case06, case07,<br>case11|`case06` line 4 (LD<br>R2,[R0]): flags:<br>0000→1000|
|M08|`control_unit`|BCS tests carry-<br>clear (condition<br>mux input<br>inverted)|Control (branch<br>condition)|case04, case05|`case04` line 11<br>(BMI 0x00e): pc:<br>00c→022, ir:<br>d80e→1eee,<br>rf_we: 0→1, rf_a:<br>0→7, rf_d: 00→ee|
|M09|`control_unit`|CMP also writes a<br>register|Control (register<br>write enable)|case04, case05,<br>case07,<br>sample01|`case04` line 3<br>(CMP R1,R2):<br>rf_we: 0→1|
|M10|`control_unit`|I/O instruction<br>retires on every<br>wait cycle (retire<br>must pulse<br>exactly once)|Control (retire<br>handshake)|tb_io_stall,<br>case09|`case09` line 3 (IN<br>R2,0x40): pc:<br>002→001, ir:<br>e440→e340,<br>rf_we: 1→0, rf_a:<br>2→0, rf_d: a6→00|
|M11|`control_unit`|HLT does not<br>enter the<br>STOPPED state<br>(CPU never halts)|Control (FSM<br>transition)|tb_io_stall,<br>case03, case04,<br>case05, case06,<br>case07, case08,<br>case09, case10,<br>case11, case12,<br>sample01,<br>sample02|`tb_io_stall`:<br>HLT/retire count<br>mismatch:<br>halted=0<br>retires=5|
|M12|`dsd8_cpu`|OUT instruction<br>also writes the<br>register file<br>(write suppress<br>removed)|Datapath<br>(writeback<br>enable)|case08, case09,<br>case10,<br>sample01,<br>sample02|`case08` line 9<br>(OUT 0x02,R7):<br>rf_we: 0→1, rf_a:<br>0→7|
|M13|`instr_decoder`|Decoder swaps<br>rs1 and rs2 bit<br>fields|Decoder field<br>slicing|case03, case04,<br>case05, case06,<br>case11,<br>sample01,<br>sample02|`case03` line 7<br>(SUB R6,R5,R1):<br>rf_d: 7f→81,<br>flags:<br>0011→0101|
|M14|`instr_decoder`|Branch/jump<br>target truncated<br>to 8 bits (bit 8<br>lost)|Decoder field<br>slicing|**NONE**<br>**(survived)**|–|
|M15|`io_bus`|io_bus ignores<br>the peripheral's<br>ready (no stall)|I/O handshake|**NONE**<br>**(survived)**|–|
|M16|`data_memory`|Data memory<br>initialised with<br>garbage instead<br>of zero|Memory<br>initialisation|case07|`case07` line 3 (LD<br>R2,[R1]): rf_d:<br>00→d7|
|M17|`prog_counter`|PC resets to 1<br>instead of 0|Reset behaviour|tb_debug_cpu,<br>tb_io_stall,<br>case03, case04,<br>case05, case06,<br>case07, case08,<br>case09, case10,<br>case11, case12,<br>sample01,<br>sample02|`case03` line 1<br>(LDI R0,0xff): pc:<br>000→001, ir:<br>10ff→1201, rf_a:<br>0→1, rf_d: ff→01|
|M18|`register_file`|Writes to R0 are<br>silently ignored|Register file|case03, case06|`case03` line 3<br>(ADD R2,R0,R1):<br>rf_d: 00→01,<br>flags:<br>1010→0000|
|M19|`flags_reg`|Flags register<br>ignores its write-<br>enable|Flag preservation|case03, case04,<br>case05, case06,<br>case07, case08,<br>case09, case10,<br>case11, case12,<br>sample01,<br>sample02|`case03` line 2<br>(LDI R1,0x1):<br>flags:<br>0000→1000|
|M20|`dsd8_debug_tap`|TAP IDCODE<br>value wrong|Debug TAP|tb_debug_tap|`tb_debug_tap`:<br>IDCODE<br>mismatch: got<br>44534439|
|M21|`dsd8_debug_tap`|TAP STATUS<br>reports inverted<br>halted bit|Debug TAP|tb_debug_tap|`tb_debug_tap`:<br>STATUS<br>mismatch: got<br>1b2a4abc|
|M22|`dsd8_cpu`|Single-step never<br>re-halts after one<br>instruction|Debug (step<br>logic)|tb_debug_cpu|`tb_debug_cpu`:<br>first step<br>mismatch:<br>halted=0<br>pc=003<br>retires=7|
|M23|`dsd8_cpu`|Breakpoint re-<br>triggers<br>immediately<br>after resume<br>(skip flag<br>removed)|Debug<br>(breakpoint logic)|tb_debug_cpu|`tb_debug_cpu`:<br>breakpoint<br>mismatch:<br>halted=1<br>pc=002<br>retires=4|
|M24|`dsd8_cpu`|OUT sends the<br>wrong register<br>(rs1 instead of<br>source field)|Datapath (I/O<br>data path)|tb_io_stall,<br>case09|`case09` line 3 (IN<br>R2,0x40): rf_d:<br>a6→00|
|M25|`dsd8_cpu`|ST reads its<br>source register<br>from rs2 instead<br>of the rd field|Datapath (read-<br>address mux)|case06, case11|`case06` line 3 (ST<br>[R0],R1): mem_d:<br>a5→ff|
|M26|`dsd8_cpu`|Retire record<br>reports flags<br>before (not after)<br>the instruction|Trace / retire<br>interface|case03, case04,<br>case05, case07,<br>case09, case11,<br>case12,<br>sample01,<br>sample02|`case03` line 3<br>(ADD R2,R0,R1):<br>flags:<br>1010→0000|
|M27|`control_unit`|JMP does not<br>load the PC (falls<br>through)|Control (PC load)|tb_debug_cpu,<br>case12,<br>sample01|`case12` line 4<br>(OR R3,R1,R2):<br>pc: 004→003, ir:<br>7650→1eee, rf_a:<br>3→7, rf_d: ff→ee,<br>flags:<br>0100→0000|
|M28|`dsd8_cpu`|Store to address<br>0xFF is dropped|Memory<br>(boundary<br>address)|case06|`case06` line 3 (ST<br>[R0],R1):<br>mem_we: 1→0,<br>mem_a: ff→00,<br>mem_d: a5→00|

**Totals: 28 bugs injected, 26 caught by the original tests, 2 survived (M14, M15) – both caught by the two extra tests of Document 08 §6.**

###### Patterns (what the table teaches).

- **ALU and flag bugs (M01–M06, M19)** are caught within the first 3–10 instructions of `case03` / `case05` _and_ by the random ALU test – cost of finding: minutes.

- **Control-unit bugs (M07–M11, M27)** are caught by the programs that exercise exactly that control path ( `case06` for flags-preserved on LD, `case04` for branches, `case09` for I/O waits).

- **Wiring/slicing bugs (M12, M13, M24, M25)** produce wrong data in the very first instruction that uses the wire.

- **Reset/initialisation bugs (M16, M17)** are caught immediately (garbage in a never-written byte; PC starts at 1).

- **Debugger bugs (M20–M23)** are invisible to conformance and are caught only by the two debug unit tests – the conformance harness has no debugger.

- **Survivors (M14, M15)** are _absences_ : a test that nobody wrote, not a test that failed. These are the expensive bugs in real projects.

### 5. Your bug log, filled in (honest version)

Format of `doc/bug_log_template.md` . The "found by" categories are the template's own four: _unit test / conformance diff / review / inspection_ . The entries below are the findings of **this analysis (2026-12-03)** ; rows 11+ are for the bugs you remember – fill them in honestly.

|**#**|**Date**|**Module**|**Symptom**|**Found by**|**Root cause**|**Time to fix**|**PR**|
|---|---|---|---|---|---|---|---|
|1|2026-12-01|scripts/lint.sh<br>(tooling)|`make all`<br>stops at lint<br>on<br>Windows|review<br>(running the<br>flow)|script needs a<br>Unix shell; WSL<br>had no<br>distribution|minutes (ran Verilator<br>natively)|–|
|2|2026-12-03|tests<br>(conformance)|removing<br>the<br>peripheral<br>handshake<br>is not<br>detected|review<br>(mutation<br>study)|trace has no<br>timing|≈ 30 min<br>(<br>`tb_io_protocol.v`)|–|
|3|2026-12-03|tests<br>(conformance)|jump target<br>truncated<br>to 8 bits<br>not<br>detected|review<br>(mutation +<br>coverage)|no program uses<br>addresses ≥<br>0x100|≈ 15 min<br>(<br>`case13_high_jump.asm`)|–|
|4|2026-12-03|tb_debug_cpu|passes in<br>Icarus, fails<br>in Verilator|review<br>(second<br>simulator)|unsynchronised<br>`rst_n = 1` at<br>clock edge|open|–|
|5|2026-12-03|dsd8_debug_tap|CPU stalls if<br>TCK does<br>not pulse<br>during<br>reset|unit test<br>(session<br>testbench)|TAP registers<br>reset on TCK|worked around in<br>testbench|–|
|6|2026-12-03|dsd8_cpu<br>(debug)|second<br>RUN does<br>not leave a<br>breakpoint|unit test<br>(session)|RUN is edge-<br>detected,<br>`run_request` still<br>1|documented (STEP then<br>RUN)|–|
|7|2026-12-03|data_memory|unwritten<br>bytes read<br>X in a<br>netlist<br>without init<br>values|unit test<br>(gate-level<br>sim)|zero-init is an<br>`initial` value|documented|–|
|8||||||||
|…||_(add the bugs_<br>_you really hit,_<br>_with real times)_||||||

## Document 10 - Gate-Level Implementation

Yosys synthesis, per-module gate counts, schematics, real netlists, gatelevel simulation

### 1. What "gate level" means and how it was produced

The RTL you wrote describes behaviour ( `always @(posedge clk)` , `assign` , `case` ) . A **gate-level implementation** is the same circuit expressed only with elementary gates and flip-flops: AND, NAND, OR, NOR, XOR, XNOR, NOT, 2-to-1 multiplexers (MUX) and D flip-flops (with optional enable and synchronous reset). It is what a synthesis tool produces and what would be mapped to silicon or FPGA lookup tables.

**This is a real synthesis result, not a hand drawing.** I ran the open-source synthesis tool **Yosys 0.33** on your RTL files and then simulated the generated netlist with the same 12 test programs. Handdrawn schematics of the key blocks (full adder, add/subtract unit, flag logic, branch logic, PC slice, register file) are added to make the structure understandable; each one was checked against the synthesis result or against the RTL.

|**Step**|**Yosys command**|**What happens**|
|---|---|---|
|1|`read_verilog -sv rtl/*.v`|parse the RTL|
|2|`hierarchy -top dsd8_cpu`|choose the top module|
|3|`synth -top dsd8_cpu -flatten`|translate processes and operators<br>into generic cells, merge the<br>hierarchy, optimise, turn the 256-<br>byte memory and register file into<br>flip-flops and multiplexers|
|4|`dfflegalize`|restrict flip-flops to three kinds: plain<br>D, D with enable, D with enable and<br>synchronous reset|
|5|`abc -g`<br>`AND,NAND,OR,NOR,XOR,XNOR,MUX`|map all combinational logic onto this<br>gate set (NOT is always available)|
|6|`opt_clean -purge; stat;`<br>`write_verilog`|clean up, count the cells, write the<br>netlist|

Files delivered: `gate/dsd8_cpu_gate.v` (expression-style netlist, simulatable), `gate/dsd8_cpu_gate_cells.v` (every gate as an instance of a cell such as `$_NAND_` ) , per-module netlists, the Yosys scripts, and the statistics.

### 2. Size of the design

|**Module**|**Role**|**Combinational**<br>**gates**|**Flip-flops**|**Total cells**|
|---|---|---|---|---|
|`instr_decoder`|pure wiring|0|0|0|
|`prog_counter`|9-bit PC|38|9|47|
|`flags_reg`|4-bit flag register|4|4|8|
|`control_unit`|FSM + decode +<br>branch mux|51|3|54|
|`io_bus`|port decode + LED/7-<br>seg registers|83|24|107|
|`alu`|8 operations + 4<br>flags|227|0|227|
|`register_file`|8 x 8 flip-flops + 2<br>read mux trees|201|64|265|
|`data_memory`|256 x 8 RAM as flip-<br>flops|5085|2048|7133|
|`dsd8_debug_tap`|debug TAP (add-on)|277|75|352|
|`dsd8_cpu`|**whole CPU incl.**<br>**RAM, debug**<br>**removed**|5722|2128|7850|
|`dsd8_cpu_impl`|whole CPU incl. RAM<br>**and**debug logic|6388|2458|8846|

![Figure 2.1](assets/fig-p0142-00.png)

_Figure 2.1 – Gate and flip-flop count per module (data memory omitted: 5,085 gates + 2,048 flip-flops, 90 % of the CPU)._

###### What this shows

- The **256-byte data memory dominates** : 2,048 flip-flops (one per bit) plus about 5,000 gates for write decoding and the 256-to-1 read multiplexers. **Without it the entire CPU logic is only about 717 cells** (7,850 − 7,133): 227 ALU gates, 265 register-file cells, 54 control, 47 PC, 107 I/O bus (rounded by cross-module optimisation).

- The **decoder is free** (0 cells): it is only wires.

- The **decoder is free** (0 cells): it is only wires. • The **control unit is tiny** – 51 gates and 3 flip-flops – which is the benefit of a single-cycle, hard-wired design with a regular opcode map (for example `flags_we` is one XOR gate on two opcode bits).

- The **debug add-on** costs +996 cells inside the CPU (330 flip-flops: the shadow registers, trace buffer and synchronisers; 666 gates) and +352 cells for the TAP: ≈ 1,350 cells in total, and **all of it disappears** in `dsd8_cpu` where the debug ports are tied off.

- Whole CPU with RAM and without debug: **7,850 cells, 2,128 flip-flops** ; with debug logic: **8,846 cells, 2,458 flip-flops** .

Cell types of the CPU (after mapping): NAND 3581, DFFE_PP 2048, AND 1812, MUX 132, NOT 101, SDFFE_PP0P 73, OR 58, NOR 22, XOR 12, SDFF_PP0 4, XNOR 4, DFF_P 3.

### 3. The building blocks at gate level

**3.1 Full adder – the cell of the ALU**

![Figure 3.1](assets/fig-p0144-01.png)

_Figure 3.1 – One-bit full adder: sum = a ⊕ b ⊕ cin; cout = a·b + (a ⊕ b)·cin. Five gates per bit._

**3.2 The add/subtract unit**

![Figure](assets/fig-p0145-01.png)

- _Figure 3.2 – 8-bit adder/subtractor as a chain of eight full adders. For SUB/CMP every bit of B is inverted by an XOR with_ _`sub` and_ _`sub` is also the carry-in; so A − B = A + ~B + 1. The carry out of bit 7 is the C flag._

In the synthesised netlist ABC restructures this freely (the whole ALU becomes 227 gates with a longest path of 19 gate levels, including the operation select), but the function is identical. The ripple-carry form is the one to draw in an exam: it shows why the carry flag means "no borrow" for subtraction.

##### 3.3 Flag logic

![Figure 3.3](assets/fig-p0147-01.png)

_Figure 3.3 – Z is an 8-input NOR (two levels of gates), N is the result MSB, C is the adder carry out (or the shifted-out bit), V uses the signs of A, B′ and the result._

Flag register at gate level (Yosys result, verbatim): four flip-flops, each with a **synchronous reset** and an **enable** :

```
always @(posedge clk)
  if (~rst_n)        flags_out[0] <= 1'h0;
  else if (flags_we) flags_out[0] <= flags_in[0];      // the same for bits 1, 2, 3
```

![Figure 3.4](assets/fig-p0149-00.png)

_Figure 3.4 – Real Yosys netlist of_ _`flags_reg` : four_ _`$_SDFFE_` flip-flops (reset + enable) and four inverters for_ _`rst_n` – 8 cells._

**3.4 Branch-condition logic**

![Figure 3.5](assets/fig-p0150-01.png)

_Figure 3.5 –_ _`branch_taken = flag[cond[2:1]] ⊕ cond[0]` : two levels of 2:1 multiplexers choose Z, C, N or V, and one XOR inverts the result for BNE/BCC/BPL/BVC._

Yosys found **the same structure on its own** (see the real netlist in Figure 4.1: three `$_MUX_` cells, one `$_XOR_` , one `$_XNOR_` ) .

**3.5 Program counter**

![Figure](assets/fig-p0152-01.png)

- _Figure 3.6 – One of the nine identical PC bit slices: half-adder incrementer,_ _`pc_load` multiplexer,_ _`pc_en` hold multiplexer, synchronous reset AND, D flip-flop. Yosys implements it with 9 enable+reset flip-flops and 38 gates._

![Figure 3.7](assets/fig-p0153-00.png)

_Figure 3.7 – Real Yosys netlist of_ _`prog_counter` (47 cells: 9 flip-flops, 7 XOR for the incrementer sum bits, AND/NAND for the carry chain, 8 MUX for load/hold)._

##### 3.6 Register file

![Figure 3.8](assets/fig-p0154-01.png)

_Figure 3.8 – Register file: write decoder and 64 enable flip-flops; two read multiplexer trees (7 MUX per bit per port = 112 MUX cells, exactly as synthesised)._

##### 3.7 ALU netlist

::: wide tall

![Figure 3.9](assets/fig-p0155-02.png)

_Figure 3.9 – Real Yosys netlist of the ALU (227 combinational cells: NAND 86, AND 77, OR 31, XOR 14, NOT 11, NOR 7, XNOR 1). No flip-flops: it is pure combinational logic._ :::

##### 3.8 Data memory

256 × 8 bits = **2,048 enable flip-flops** ( `$_DFFE_PP_` , enabled by `we & (addr == k)` ). Around them the synthesiser placed 5,085 gates (3,400 NAND, 1,673 AND, 8 NOR, 4 NOT) that implement the 8-bit writeaddress decoder (256 select lines) and the 256-to-1 read selection for each of the 8 bits; for this block Yosys preferred AND/NAND trees over MUX cells. It is the only large structure in the CPU.

### 4. The control unit at gate level

###### ::: wide tall

![Figure 4.1](assets/fig-p0156-02.png)

_Figure 4.1 – Real Yosys netlist of_ _`control_unit` : 51 gates + 3 flip-flops (the FSM was re-encoded one-hot: RUN, IO_WAIT, STOPPED). Inputs on the left (clk, rst_n, opcode, cond, flags, io_ready), outputs on the right._ :::

Its logic equations (Document 07, §4.1) were verified twice: against the RTL over all **16,512** input combinations (0 mismatches) and against the simplified Boolean forms by truth table. Real gate-level lines from the generated netlist, for comparison:

```
assign pc_load  = _42_ & _43_;
assign mem_we   = _15_ & _25_;
assign flags_we = ~(_24_ | _30_);         // NOR of two opcode-derived terms = op3 XOR op2
```

### 5. Critical path

|**Block**|**Longest path (gate levels)**|
|---|---|
|`register_file` read|4|
|`control_unit`|7|
|`prog_counter`|11|
|`alu`|19|
|**whole CPU (flattened)**|**28**|

The whole-CPU path (28 levels) runs from a register or memory read through the ALU and the write-back mux to the register-file write data: it sets the minimum clock period. (Measured with Yosys `ltp` , topological depth; actual delay depends on the technology.)

### 6. Gate-level simulation – does the netlist behave like the RTL?

The synthesised netlist replaced `dsd8_cpu` in the conformance harness and all 12 programs were run again, comparing with the golden traces:

|**Netlist form**|**Result**|
|---|---|
|expression style(<br>`dsd8_cpu_gate.v` )|**12 / 12 identical to the golden traces**|
|cell-instance style(<br>`dsd8_cpu_gate_cells.v`+ Yosys<br>`simcells.v`)|11 / 12 –<br>`case07_zero_memory` fails|

The one failure is instructive. `case07_zero_memory` reads a never-written byte and expects 0x00. In the expression-style netlist the memory flip-flops keep their initial value ( `reg [7:0] mem[0] = 8'h00;` ); in the cell-instance style every flip-flop is a library cell ( `$_DFFE_PP_` ) **without initial value** , so the byte reads `X` . Conclusion: **your data-memory zero-initialisation is an** **`initial` value, not hardware reset** . It is correct for simulation and for an FPGA (initial values are loaded with the bitstream), but a flow that discards initial values would need a reset/clear sequence. This is finding F6 in Document 09.

### 7. Reproduce it yourself

```
yosys -p "read_verilog -sv rtl/dsd8_cpu.v rtl/prog_counter.v rtl/instr_decoder.v rtl/register_file.v \
          rtl/alu.v rtl/flags_reg.v rtl/data_memory.v rtl/control_unit.v; \
          hierarchy -top dsd8_cpu; synth -top dsd8_cpu -flatten; \
          abc -g AND,NAND,OR,NOR,XOR,XNOR,MUX; opt_clean -purge; stat; write_verilog dsd8_cpu_gate.v"
iverilog -g2005 -s tb_dsd8 -o gate.vvp dsd8_cpu_gate.v rtl/instr_memory.v rtl/io_bus.v sim/peripherals.v
tb/tb_dsd8.v
vvp gate.vvp +IMAGE=build/conformance/sample01_multiply.hex +TRACE=gate.trace
```

All scripts ( `gate/*.ys` , `gate/run_gate_sim.sh` ) are in the delivered ZIP.

### 8. Glossary of the cells

|**Cell**|**Meaning**|
|---|---|
|NOT / AND / OR / NAND / NOR / XOR / XNOR|the basic logic gates|
|MUX|2-to-1 multiplexer: output = select ? B : A|
|`$_DFF_P_`|D flip-flop, rising edge|
|`$_DFFE_PP_`|D flip-flop with enable (keeps its value when enable = 0)|
|`$_SDFFE_PP0P_`|D flip-flop with enable and**synchronous**reset to 0 (used<br>by PC, register file, flags, I/O registers)|

## Document 11 - How the Hardware Recognizes Things

Opcode, fields, ports, branches, ready, debugger: the gates behind every recognition

### 1. The principle: hardware does not "understand", it compares and routes

A processor has no idea what an instruction _means_ . It contains only two kinds of mechanism:

- **Comparators** – a few AND/XOR gates that output 1 when a group of wires equals a fixed bit pattern. This is how it "recognises" an opcode, a port number, a branch condition, an address.

- **Routers** – multiplexers and enable signals that, depending on those 1/0 results, decide which wires are connected and which registers change at the next clock edge.

"Recognising" therefore always means: _a bit pattern → a few gates → a control line that is 1 → some data is routed or latched_ . This document walks through **everything the DSD-8 hardware recognises** , how, and with which gates.

### 2. Recognition map – what, how, where

|**What is recognised**|**Bits looked at**|**Mechanism (gates)**|**Where**|**Effect**|
|---|---|---|---|---|
|**Which instruction**|opcode<br>`IR[15:12]`|4-input AND of the<br>opcode bits (some<br>inverted) per<br>instruction, e.g.<br>`isE`<br>`= op3·op2·op1·¬op0`|`control_unit`|selects the whole<br>control row (§3)|
|**"Does this**<br>**instruction set the**<br>**flags?"**|`op3`,<br>`op2`|one XOR gate:<br>`op3 ⊕`<br>`op2` is 1 exactly for<br>opcodes 4…B|`control_unit`|`flags_we`|
|**Which registers**|`rs1`<br>`[8:6]`,<br>`rs2`<br>`[5:3]`,<br>`rd`<br>`[11:9]`|**no comparison at**<br>**all**: the 3-bit fields<br>are wired straight to<br>the register-file<br>address inputs (read:<br>8:1 mux selects,<br>write: 3→8 decoder)|decoder →<br>`register_file`|operand / destination<br>selection|
|**Store/OUT source**<br>**register**|opcode = 3 or E|small OR-of-ANDs<br>steers the<br>`ra2` mux<br>to<br>`rd` instead of<br>`rs2`|`dsd8_cpu_impl`|`rd2` carries the data<br>to write|
|**Immediate**<br>**constant**|`IR[7:0]`|wires;<br>`wb_sel = 10`<br>routes them to the<br>register-file write<br>data|decoder → write-back<br>mux|`LDI`|
|**IN or OUT**|`IR[8]`(<br>`io_dir`)|one wire; AND with<br>`io_rd`/<br>`io_wr`|`dsd8_cpu_impl`|direction of the<br>transfer|
|**Which port / which**<br>**device**|`IR[7:0]` =<br>`io_port`|equality comparators<br>`io_port == 0x00`,<br>`==`<br>`0x01`,<br>`== 0x02`,<br>`==`<br>`0x10`,<br>`== 0x11`,and<br>`io_port ≥ 0x20` (=<br>any of bits 7:5 set)|`io_bus`|read-data mux,<br>register enables,<br>"peripheral" request|
|**Device ready**|`periph_ready`|`io_ready = ¬request`<br>`+ ¬peripheral_port`<br>`+ periph_ready` (a 3-<br>input OR)|`io_bus`|releases the FSM<br>from IO_WAIT|
|**Which branch**<br>**condition**|`cond = IR[11:9]`|4:1 mux of the flags<br>selected by<br>`cond[2:1]`,then XOR<br>with<br>`cond[0]`|`control_unit`|`branch_taken`|
|**Branch taken / not**|flags<br>`Z N C V`|the result of the XOR<br>above AND-ed with<br>`isBranch`|`control_unit`|`pc_load`|
|**Jump target**|`IR[8:0]`|wires to the PC's load<br>input|decoder →<br>`prog_counter`|new PC|
|**End of program**|opcode = 0xF|`isF` = AND of 4<br>opcode bits → FSM<br>next state =<br>STOPPED|`control_unit`|`halted`|
|**Need to wait**|opcode = 0xE and<br>state|FSM: RUN &<br>`isE` →<br>IO_WAIT; stays while<br>`io_ready = 0`|`control_unit`|holds PC, delays<br>retire|
|**Result = 0,**<br>**negative**|result bits|8-input NOR; result<br>bit 7|`alu`|Z, N|
|**Carry / overflow**|adder carry,<br>operand/result signs|carry-out wire; XOR/<br>AND of three sign<br>bits|`alu`|C, V|
|**Reset**|`rst_n`|the control/state flip-<br>flops (PC, register<br>file, flags, FSM, I/O<br>registers, debug<br>registers) have a<br>synchronous-reset<br>AND gate; the data-<br>memory array is<br>zeroed by initial<br>values instead|all modules|state returns to its<br>initial value|
|**Unused opcode in**<br>**the ALU**|`op` ∉ {4…B}|default of the ALU<br>`case` → result 0|`alu`|harmless (flags are<br>not stored for those<br>opcodes anyway)|
|**Instruction**<br>**completed**|state &<br>`io_ready`|`retire = run·¬isE +`<br>`iow·rdy`|`control_unit`|one retire pulse|
|**Stop request**<br>**(debug)**|`halt_sync`|flip-flop<br>`debug_stopped`,<br>gating AND on all<br>enables|`dsd8_cpu_impl`|CPU frozen|
|**Single-step**<br>**request**|`step_sync ≠`<br>`step_sync_d`|one XOR gate<br>comparing the signal<br>with its delayed copy<br>(edge detector)|`dsd8_cpu_impl`|one instruction|
|**Breakpoint**|`imem_addr` vs<br>`break_addr`|nine XNOR gates (bit-<br>wise equality) + AND<br>tree, AND<br>`break_enable`,AND<br>¬skip|`dsd8_cpu_impl`|`breakpoint_hit`|
|**TAP command**|`cmd = IR[1:0]` of<br>CONTROL, 4-bit<br>`current_ir`|2-bit / 4-bit<br>comparators and a<br>`case`|`dsd8_debug_tap`|halt/step/run, which<br>register is captured|
|**TAP state**|`tms` and the 4-bit<br>state|next-state logic of<br>the 16-state FSM|`dsd8_debug_tap`|scan sequencing|
|**Test finished**|`halted`|harness waits until it<br>is 1|`tb_dsd8`|stop simulation|

### 3. Opcode recognition in detail

The control unit contains one comparator per instruction it must distinguish. With `op3 op2 op1 op0` the opcode bits ( `~` = inverted):

|**Opcode**|**Instruction**|**Recognised by**|**Used for**|
|---|---|---|---|
|0x0|NOP|`~op3 ~op2 ~op1 ~op0`|no special output (default<br>row)|
|0x1|LDI|`~op3 ~op2 ~op1 op0`|`rf_we`,<br>`wb_sel = 10`|
|0x2|LD|`~op3 ~op2 op1 ~op0`|`rf_we`,<br>`wb_sel = 01`|
|0x3|ST|`~op3 ~op2 op1 op0`|`mem_we`;<br>`ra2` mux|
|0x4–0x7|ADD…OR group|`~op3 · op2`|`flags_we` (via XOR rule),<br>`rf_we`|
|0x8–0xA|XOR/SHL/SHR|`op3 · ~op2` and not CMP|`flags_we`,<br>`rf_we`|
|0xB|CMP|`op3 ~op2 op1 op0`|`flags_we` but**not**<br>`rf_we`|
|0xC|JMP|`op3 op2 ~op1 ~op0`|`pc_load`|
|0xD|Bcc|`op3 op2 ~op1 op0`|`pc_load` if<br>`branch_taken`|
|0xE|IN/OUT|`op3 op2 op1 ~op0`|state change to IO_WAIT;<br>the<br>`ra2` mux|
|0xF|HLT|`op3 op2 op1 op0`|state change to STOPPED|

The decoder itself does nothing: every field is available at all times. This is what makes the design **fast and tiny** – recognition happens in parallel, in about three gate levels.

##### 3.1 Same bits, different meaning

The same instruction bits mean different things depending on the opcode, and the hardware needs no "mode":

|**Bits**|**`ADD`**|**`LDI`**|**`IN` /**<br>**`OUT`**|**`Bcc` / **<br>**`JMP`**|**`LD` / **<br>**`ST`**|
|---|---|---|---|---|---|
|11:9|rd|rd|register|cond (Bcc)|rd (LD) / source<br>(ST)|
|8|rs1 bit|0|**direction**|address bit 8|rs1 bit|
|8:6|rs1|–|(rs1 bits,<br>ignored)|address bits|rs1|
|7:0|rs1 low, rs2, 000|**imm8**|**port**|address bits 7:0|rs1 low, zeros|

Only _wires_ are shared; what changes is **which control line is 1** , so which unit uses those wires.

### 4. Three instructions followed through the hardware

##### 4.1 `ADD R3, R3, R1` = `0x46C8`

```
0100 011 011 001 000
```

|**Step**|**What the hardware sees**|**Recognition**|**Result (measured,**<br>**Document 03 cycle 11)**|
|---|---|---|---|
|1|PC = 0x007 → ROM returns<br>`0x46C8`|–|`imem_data = 46C8`|
|2|opcode =<br>`0100`|`op3 ⊕ op2 = 1` →<br>alu_range; not<br>`isB`,not<br>`isE`|`rf_we = 1`,<br>`flags_we = 1`,<br>`wb_sel = 00`,<br>`mem_we = 0`,<br>`pc_load = 0`,<br>`pc_en = 1`,<br>`retire = 1`|
|3|`rs1 = 011`,<br>`rs2 = 001`|wired to read mux selects<br>(<br>`ra2` mux passes<br>`rs2`<br>because opcode ≠ 3, E)|`rd1 = R3`,<br>`rd2 = R1`|
|4|ALU<br>`op = 0100`|the ALU's<br>`case` selects the<br>adder|result = R3 + R1, flags<br>computed|
|5|`rd = 011`|write decoder selects R3;<br>`rf_we = 1`|at the clock edge R3 ←<br>result, flags ← ALU flags,<br>PC ← PC + 1|

##### 4.2 `BEQ 0x00A` = `0xD00A` after a `CMP` that found equality (Z = 1)

```
1101 000 0 0000 1010
```

|**Step**|**Recognition**|**Result**|
|---|---|---|
|opcode<br>`1101`|`isBranch` =<br>`op3·op2·~op1·op0`|`pc_load` candidate|
|`cond = 000`|`cond[2:1] = 00` → mux selects Z;<br>`cond[0] = 0` → no inversion|`branch_taken = Z = 1`|
|`pc_load = isBranch · branch_taken`<br>`= 1`||PC ←<br>`addr9 = 0x00A` at the clock<br>edge|
|`rf_we = mem_we = flags_we = 0`|opcode 0xD is outside 4…B and ≠ 1,<br>2, 3|nothing else changes|

If Z were 0 the same hardware would produce `pc_load = 0` and the PC would increment.

##### 4.3 `OUT 0x40, R1` = `0xE340` (to the slow peripheral)

```
1110 001 1 0100 0000
```

|**Cycle**|**State**|**Recognition**|**Effect**|
|---|---|---|---|
|1|RUN|opcode<br>`1110` →<br>`isE`|`pc_en = 0`,<br>`retire = 0`,<br>next state IO_WAIT|
|2|IO_WAIT|`io_rd = io_wr = 1`;CPU<br>keeps<br>`io_wr` because<br>`io_dir = IR[8] = 1`;<br>`io_port = 0x40 ≥ 0x20` →<br>`peripheral_port`;<br>`rd2` =<br>R1 (the<br>`ra2` mux selected<br>`rd`)|request to SLOW_ECHO,<br>`periph_ready = 0` →<br>`io_ready = 0` → stay|
|3…n|IO_WAIT|counter counts down inside<br>the peripheral|PC frozen, no retire|
|n+1|IO_WAIT|`periph_ready = 1` →<br>`io_ready = 1`|`retire = 1`,<br>`pc_en = 1`,<br>FSM → RUN (the peripheral<br>had already captured the<br>byte when the request<br>started)|

### 5. How the debugger recognises things

|**Event**|**Recognised by**|**Detail**|
|---|---|---|
|"Shift an instruction now"|TAP FSM state = Shift-IR|the walk TMS = 1,1,0,0 from Run-<br>Test/Idle|
|"Which register is being scanned"|4-bit<br>`current_ir` compared with the<br>constants 1…5|selects what<br>`CAPTURE_DR` copies|
|"Halt now"|`cmd = 01` in the CONTROL word at<br>Update-DR|sets<br>`halt_request`;the CPU sees it<br>two clocks later|
|"One step"|`debug_step_sync ≠`<br>`debug_step_sync_d`|XOR edge detector|
|"Run"|`debug_run_sync ·`<br>`¬debug_run_sync_d`|rising-edge detector|
|"Stop at address 0x002"|`imem_addr == break_addr_sync`|9 XNOR + AND, gated by enable and<br>`¬breakpoint_skip`|
|"The step is finished"|`retire` while<br>`step_active`|sets<br>`debug_stopped` again|
|"Which of the last 8 instructions"|`trace_read_addr = write_ptr − 1 −`<br>`trace_index`|subtractor on a 3-bit pointer|

### 6. How the software and the test environment recognise things

|**Who**|**What**|**How**|
|---|---|---|
|Assembler|mnemonic, register, number, label|a dictionary of mnemonics, regular<br>expressions for<br>`R0..R7`,numbers<br>(<br>`0x`,<br>`0b`,decimal), labels resolved in<br>pass 1|
|Golden simulator|the same instruction set|the same opcode table, written<br>independently in Python|
|Conformance runner|"equal or different"|exact string comparison of trace lines|
|Unit testbenches|`TESTBENCH: PASS` /<br>`FAIL`|the scripts search the simulator<br>output for these words|
|Harness|program end|`halted = 1`|
|Waveform viewer|nothing – it only displays values|–|

### 7. What the hardware does not recognise

- **Illegal instructions** do not exist: all 16 opcodes are defined (0xE and 0xF have special meaning), so there is no trap or "illegal opcode" exception. Fields that an instruction does not use are simply ignored.

- **Reading an undefined ROM word** (address beyond the loaded program) gives `X` in simulation; the hardware has no protection – a program must end with `HLT` .

- **Overflow is not an error** : V is only a flag; the program (or a `BVS` ) must test it.

-

- **Unmapped I/O ports** are not flagged: reads give 0, writes vanish.

-

- The CPU does not know whether data in a register is signed or unsigned: the same bits give N (signed view) and C (unsigned view); the programmer picks the matching branch (BMI/BPL/BVS vs BCS/BCC).
