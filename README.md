# DSD-8 — 8-Bit Microprocessor with JTAG-Style Debug Add-On

> A complete Digital System Design project: an 8-bit microprocessor in Verilog, a JTAG-style debug interface using only **TCK, TMS, TDI and TDO**, real simulation waveforms, Yosys synthesis, Xilinx 7-series FPGA mapping, and a SKY130 ASIC place-and-route flow ending in a real **GDSII layout**.

![Team and delegation of tasks](figures/team_delegation.png)

## Team and delegation of tasks

We are a three-member team in the **Digital System Design** course at **Sukkur IBA University**, supervised by **Dr. Asim Samejo**.

| Team member | CMS ID | Delegated responsibility |
|---|---|---|
| **Sayed Ahmed Ali Shah** | 133-23-0032 | Datapath Architecture |
| **Jai Kumar** | 133-23-0027 | Control & System Integration |
| **Sagar Ali** | 133-23-0008 | JTAG Debugger, Tools & CI |

The delegation matches the architecture of the project:

- **Datapath Architecture** — registers, ALU, memories and data movement.
- **Control & System Integration** — instruction control, top-level wiring, I/O behaviour and complete-system operation.
- **JTAG Debugger, Tools & CI** — TAP/debug add-on, simulation flow, testbenches and automated checking.

---

## Table of contents

- [Project summary](#project-summary)
- [Main features](#main-features)
- [Core architecture](#core-architecture)
- [Instruction set](#instruction-set)
- [How an instruction executes](#how-an-instruction-executes)
- [What is JTAG?](#what-is-jtag)
- [How JTAG is converted into 4 pins](#how-jtag-is-converted-into-4-pins)
- [JTAG architecture in this project](#jtag-architecture-in-this-project)
- [JTAG commands](#jtag-commands)
- [Halt, step, breakpoint and trace](#halt-step-breakpoint-and-trace)
- [Waveforms](#waveforms)
- [Gate-level logic](#gate-level-logic)
- [Verification](#verification)
- [Yosys synthesis](#yosys-synthesis)
- [Xilinx 7-series FPGA mapping](#xilinx-7-series-fpga-mapping)
- [SKY130 ASIC flow and GDSII](#sky130-asic-flow-and-gdsii)
- [Repository structure](#repository-structure)
- [How to run](#how-to-run)
- [Honest limits](#honest-limits)
- [Full report](#full-report)
- [References](#references)

---

## Project summary

**DSD-8** is an 8-bit microprocessor written in Verilog. It executes fixed-length 16-bit instructions, normally completing one ordinary instruction in **one clock cycle**. The design includes:

- 8 general-purpose registers, `R0`–`R7`
- 9-bit program counter
- 512 × 16-bit instruction memory
- 256-byte data memory
- 8-bit ALU
- Flags `{Z, N, C, V}`
- Memory load/store
- Conditional branches
- Input/output handshake
- Halt instruction
- JTAG-style debug add-on with halt, single-step, run, breakpoint, register readback, status readback and instruction trace

The most important idea of the project is simple:

> **The CPU is parallel inside, but JTAG communication is serial outside. Context replaces wires.**

Inside the chip, many signals exist at the same time. Outside the chip, the debugger uses only four mandatory JTAG signals and sends information **one bit at a time**.

---

## Main features

| Feature | DSD-8 implementation |
|---|---|
| Data width | 8 bits |
| Instruction width | 16 bits |
| Registers | `R0`–`R7`, each 8 bits |
| Program counter | 9 bits |
| Instruction memory | 512 × 16 bits |
| Data memory | 256 bytes |
| Ordinary instruction timing | 1 cycle, CPI = 1 |
| I/O behaviour | Stalls until `io_ready` |
| Flags | Zero `Z`, Negative `N`, Carry `C`, Overflow `V` |
| Debug interface | JTAG-style TAP |
| JTAG pins | `TCK`, `TMS`, `TDI`, `TDO` |
| Debug commands | IDCODE, CONTROL, STATUS, REG_READ, TRACE_READ |
| Debug actions | Halt, step, run, breakpoint |
| Trace | Last 8 retired instructions |
| FPGA synthesis | Yosys Xilinx 7-series mapping |
| ASIC flow | SKY130 synthesis, OpenROAD place-and-route, GDSII |

---

## Core architecture

![DSD-8 core architecture](figures/02_core_architecture.png)

The processor follows a Harvard-style organization: instruction memory and data memory are separate. This allows instruction fetch and data access to use separate paths.

Main blocks:

1. **Program counter** — stores the current instruction address.
2. **Instruction memory** — returns the 16-bit instruction.
3. **Instruction decoder** — extracts opcode and operand fields.
4. **Register file** — reads source registers and writes destination register.
5. **ALU** — performs arithmetic, logic and shift operations.
6. **Flags register** — stores `Z`, `N`, `C`, `V`.
7. **Data memory** — supports load and store.
8. **Control unit** — generates control signals and manages RUN, IO_WAIT and STOPPED states.
9. **I/O bus** — connects the CPU to external input/output devices.
10. **Debug logic** — allows JTAG halt, step, breakpoint and trace.

### Instruction format

![Instruction format](figures/03_instruction_format.png)

| Field | Bits | Meaning |
|---|---:|---|
| Opcode | `[15:12]` | Operation type |
| `rd` / condition | `[11:9]` | Destination register or branch condition |
| `rs1` | `[8:6]` | First source register |
| `rs2` | `[5:3]` | Second source register |
| Immediate / port | `[7:0]` | 8-bit immediate value or I/O port |
| Address | `[8:0]` | 9-bit jump/branch address |
| I/O direction | bit `[8]` | Input or output selection |

Fields overlap because different instruction types need different information. The opcode tells the hardware how to interpret the remaining bits.

---

## Instruction set

| Opcode | Instruction | Meaning |
|---:|---|---|
| `0` | `NOP` | No operation |
| `1` | `LDI` | Load immediate value into register |
| `2` | `LD` | Load from data memory |
| `3` | `ST` | Store to data memory |
| `4` | `ADD` | Addition |
| `5` | `SUB` | Subtraction |
| `6` | `AND` | Bitwise AND |
| `7` | `OR` | Bitwise OR |
| `8` | `XOR` | Bitwise XOR |
| `9` | `SHL` | Shift left |
| `A` | `SHR` | Logical shift right |
| `B` | `CMP` | Compare without register write |
| `C` | `JMP` | Unconditional jump |
| `D` | Conditional branch | Branch when selected flag condition is true |
| `E` | `IN` / `OUT` | Input/output operation |
| `F` | `HLT` | Halt processor |

Important flag rule:

> **After `SUB` or `CMP`, `C = 1` means no borrow.**

Example:

```text
ADD R3, R3, R1 = 0x46C8
```

---

## How an instruction executes

![Instruction journey](figures/04_instruction_journey.png)

For an ordinary instruction:

1. PC selects an instruction address.
2. Instruction memory returns the instruction.
3. Decoder extracts fields.
4. Register file reads source values.
5. ALU or memory produces a result.
6. Result is written back at the clock edge.
7. PC moves to the next instruction or branch target.
8. Retire signals report the completed instruction.

Control states:

| State | Meaning |
|---|---|
| `RUN` | Normal execution |
| `IO_WAIT` | Waiting for I/O device readiness |
| `STOPPED` | Halted by `HLT` or debug control |

![Control FSM](figures/05_control_fsm.png)

---

## What is JTAG?

**JTAG** is named after the **Joint Test Action Group**. The group was formed in **1985** because electronic boards were becoming dense and physical test probes could no longer reach many chip pins.

IEEE standardized the work as **IEEE Std 1149.1**, *Standard Test Access Port and Boundary-Scan Architecture*.

![JTAG history](figures/08_jtag_history.png)

JTAG originally solved a board-testing problem. Later, the same serial access mechanism became widely used for:

- Board testing
- Boundary scan
- FPGA configuration
- Processor debugging
- Firmware programming
- Manufacturing test
- Failure analysis

### Practical JTAG setup

![JTAG adapter connected to target board](figures/jtag_adapter_board.png)

A USB JTAG adapter connects the PC to the target board. The PC software drives scans, and the target TAP responds bit by bit.

### Boundary-scan architecture

![Boundary-scan architecture](figures/jtag_boundary_architecture.png)

In a full IEEE 1149.1 chip, boundary-scan cells surround the core logic near the I/O pads. They can capture pin values or drive test values through a serial scan path.

> **Important:** DSD-8 uses a JTAG-style TAP and debug registers. It does **not** implement full IEEE 1149.1 boundary scan.

### TAP registers

![TAP registers](figures/jtag_tap_registers.png)

The instruction register selects which data register is connected between TDI and TDO. A full JTAG device may contain boundary-scan, bypass, ID and other registers. DSD-8 implements IDCODE and debug registers, but not BYPASS or boundary scan.

---

## How JTAG is converted into 4 pins

![Four-pin conversion funnel](figures/jtag_4pin_funnel_fullpage.png)

JTAG does not send every internal signal on its own wire. It converts parallel internal information into a serial bit stream.

### The four mandatory pins

| Pin | Direction | Job |
|---|---|---|
| `TCK` | Host → chip | Test clock; moves one step at a time |
| `TMS` | Host → chip | Selects TAP state transitions |
| `TDI` | Host → chip | Serial data entering the chip |
| `TDO` | Chip → host | Serial data leaving the chip |

`TRST` is optional in IEEE 1149.1 and is not implemented as a separate pin in DSD-8.

### Parallel inside, serial outside

Inside DSD-8, values such as these exist in parallel:

- 9-bit PC
- 16-bit instruction
- 4 flags
- 8-bit register value
- 29-bit trace record
- breakpoint address
- halted status

A 32-bit shift register converts them into serial form:

1. **Capture** — parallel value is copied into the shift register.
2. **Shift** — bits move out through TDO one by one.
3. At the same time, new bits enter through TDI.
4. **Update** — shifted-in command is applied.

This is parallel-to-serial conversion for reading and serial-to-parallel conversion for writing.

### Capture, shift, update

![Capture shift update](figures/15_capture_shift_update.png)

The golden rule is:

> **Shifting does nothing to the CPU. UPDATE does everything.**

While bits are shifting, the CPU does not obey a half-received command. Only when the complete word has arrived and the TAP reaches UPDATE does the command take effect.

### What each pin does on every edge

| Pin | Tiny-detail behaviour |
|---|---|
| `TCK` | Rising edge advances TAP state and shift registers |
| `TMS` | Sampled on rising TCK; chooses next TAP state |
| `TDI` | Sampled on rising TCK during SHIFT; enters MSB of shift register |
| `TDO` | Presents LSB of selected shift register during SHIFT |

DSD-8 shifts **LSB first**. TDI enters at the most-significant side:

```verilog
dr_shift <= {tdi, dr_shift[31:1]};
ir_shift <= {tdi, ir_shift[3:1]};
```

### From one bit to one command

![One-bit journey](figures/jtag_bit_journey.png)

Example: selecting the CONTROL register.

1. Host navigates TAP to SHIFT-IR using TMS.
2. Host sends IR value `2` bit by bit on TDI.
3. TAP reaches UPDATE-IR.
4. CONTROL becomes the selected data register.
5. Host navigates to SHIFT-DR.
6. Host sends the 32-bit CONTROL word.
7. TAP reaches UPDATE-DR.
8. Halt, step, run or breakpoint configuration is applied.

### Anatomy of one complete debug command

![Scan anatomy](figures/jtag_scan_anatomy.png)

A complete CONTROL command uses:

- 10 TCK cycles for the instruction-register scan
- 37 TCK cycles for the data-register scan
- **47 TCK cycles total**

### Why host and chip stay synchronized

Host and chip agree on:

- Current TAP state
- Selected instruction
- Register length
- Bit order
- Capture/shift/update timing
- Completion point

Therefore both sides know what each bit means. This is why:

> **JTAG fits in four pins because context replaces wires.**

### Reading and writing at the same time

JTAG scan is full-duplex. While old data shifts out on TDO, new data shifts in on TDI during the same TCK cycles. One scan can therefore read a result and write the next command value simultaneously.

### Daisy chains

![Daisy chain](figures/12_daisy_chain.png)

Multiple JTAG devices can be connected in a chain: TDO of one device feeds TDI of the next. TCK and TMS are shared. This allows one adapter to access many chips, although scans become longer.

### Physical connector: four signals, more connector pins

![20-pin JTAG header](figures/jtag_header_20pin.png)

A real connector often has more than four physical pins. Extra pins provide ground, voltage reference, reset, GPIO or I2C. Only TCK, TMS, TDI and TDO carry the TAP protocol.

Example 20-pin header:

| Signal | Pin |
|---|---:|
| TRST* | 1 |
| TDI | 3 |
| TDO | 5 |
| TMS | 7 |
| TCK | 9 |

Header standards vary. Always check the board manual before connecting an adapter.

---

## JTAG architecture in this project

![Module architecture behind four pins](figures/jtag_module_architecture_fullpage.png)

The debug system has three layers:

### 1. TAP transport layer

Implemented in `dsd8_debug_tap.v`:

- 16-state TAP controller
- 4-bit instruction register
- 32-bit data shift register
- Capture/shift/update behaviour
- Command decoding
- TDO selection

### 2. Clock-domain crossing layer

The TAP runs on `TCK`. The CPU runs on `clk`. These clocks are independent.

Two-flop synchronizers transfer:

- Halt request
- Step toggle
- Run request
- Breakpoint enable
- Breakpoint address

![Clock synchronizer](figures/21_clock_synchronizer.png)

Safe usage rule:

> **Halt first, configure breakpoint/index, then read or run.**

### 3. CPU execution layer

Implemented inside `dsd8_cpu_impl`:

- Debug stopped state
- Single-step control
- Breakpoint comparator
- Execution gating
- Shadow registers
- Trace buffer
- Status generation

Only `dsd8_debug_top` exposes JTAG pins. The normal `dsd8_top` uses the plain CPU wrapper with debug requests tied inactive.

![Project JTAG architecture](figures/17_project_jtag_architecture.png)

---

## JTAG commands

| IR value | Command | Purpose |
|---:|---|---|
| `1` | `IDCODE` | Read device identity `0x44534438` (`DSD8`) |
| `2` | `CONTROL` | Halt, step, run, breakpoint and index configuration |
| `3` | `STATUS` | Read halted state, flags, PC and current instruction |
| `4` | `REG_READ` | Read selected shadow register |
| `5` | `TRACE_READ` | Read selected trace entry |

Undefined IR values capture zero and update does nothing. They are not BYPASS.

### CONTROL word

![CONTROL word](figures/18_control_word.png)

| Bits | Field | Meaning |
|---:|---|---|
| `[1:0]` | Command | `00` keep, `01` HALT, `10` STEP, `11` RUN |
| `[2]` | Breakpoint enable | Enables breakpoint comparison |
| `[11:3]` | Breakpoint address | 9-bit PC address |
| `[14:12]` | Register index | Selects register for REG_READ |
| `[17:15]` | Trace index | Selects trace entry |
| `[31:18]` | Reserved | Write zero |

Example: HALT with breakpoint at `0x002`:

```text
CONTROL = 0x00000015
```

### STATUS word

```text
STATUS = {2'b00, halted, flags[3:0], PC[8:0], IR[15:0]}
```

### REG_READ

Returns the selected shadow register as a zero-extended 8-bit value.

### TRACE_READ

Each trace record contains:

```text
{retire_pc[8:0], retire_ir[15:0], retire_flags[3:0]}
```

The trace stores the last 8 retired instructions. Index `0` is newest and index `7` is oldest.

---

## Halt, step, breakpoint and trace

![Halt step breakpoint](figures/20_halt_step_breakpoint.png)

### HALT

HALT sets the debug stopped state. While stopped:

- Current instruction remains visible
- PC does not advance
- Register writes are blocked
- Memory writes are blocked
- I/O requests are blocked
- Retire is blocked

### STEP

STEP uses a toggle request. The CPU synchronizes the toggle and detects either edge as one step event. Exactly one instruction is allowed to retire, then the CPU stops again.

### RUN

RUN clears the stopped state and sets breakpoint skip so execution can leave the current breakpoint address.

### Breakpoint

Breakpoint hit condition:

```text
breakpoint_enable
AND current_PC == breakpoint_address
AND breakpoint_skip == 0
AND CPU not architecturally halted
```

### Trace buffer

![Trace buffer](figures/24_trace_buffer.png)

The trace buffer records retired PC, instruction and flags. It allows the debugger to inspect recent execution history through JTAG.

---

## Waveforms

Waveforms below are real GTKWave-style green-on-black renderings generated from real VCD simulation data.

### CPU multiply loop

![CPU multiply loop waveform](figures/gtk_cpu_loop_green.png)

`sample01_multiply` computes:

```text
13 × 7 = 91 = 0x5B
```

Important observations:

- CMP leaves `flags = 2`, meaning `C = 1`, no borrow.
- BEQ is not taken while counter is non-zero.
- ADD updates the accumulator.
- SUB decrements the counter.
- JMP returns to the loop.

### I/O handshake and stall

![I/O waveform](figures/gtk_io_green.png)

The CPU enters IO_WAIT and retires the I/O instruction only when `io_ready` is observed.

### OUT and HLT ending

![CPU ending waveform](figures/gtk_cpu_end_green.png)

Final result `0x5B` is sent to output LEDs, then HLT stops the processor.

### Full 20-signal demo waveform

![Full 20-signal waveform](figures/gtk_full20_green.png)

Clean demo signals:

```text
clk, rst_n, imem_addr, imem_data, retire, retire_pc, retire_ir,
retire_flags, retire_rf_we, retire_rf_addr, retire_rf_data,
retire_mem_we, retire_mem_addr, retire_mem_data,
io_port, io_wr, io_wdata, io_ready, leds, halted
```

### JTAG IDCODE scan

![IDCODE waveform](figures/gtk_idcode_green.png)

The IDCODE scan returns:

```text
0x44534438 = "DSD8"
```

### JTAG CONTROL HALT / STEP / RUN

![CONTROL waveform](figures/gtk_control_green.png)

CONTROL commands take effect only at UPDATE-DR, not while bits are shifting.

### CPU halt / step / breakpoint

![Debug CPU waveform](figures/gtk_debug_cpu_green.png)

This waveform shows synchronization delay, single-step retirement, breakpoint stop and run/skip behaviour.

---

## Gate-level logic

### Full adder

![Full adder](figures/25_full_adder.png)

```text
sum  = a XOR b XOR cin
cout = a·b + cin·(a XOR b)
```

Nine full adders form the 9-bit ripple adder. Bit 8 provides carry.

### ALU gate level

![ALU gate level](figures/06_alu_gate_level.png)

The ALU computes:

```text
a + b' + cin
```

- ADD: `b' = b`, `cin = 0`
- SUB/CMP: `b' = ~b`, `cin = 1`
- CMP disables register write
- Z is NOR of result bits
- N is result bit 7
- Logic operations clear C and V

### JTAG shift cell

![Shift cell gate level](figures/22_shift_cell_gate.png)

Each scan bit is a multiplexer plus D flip-flop. The mux selects capture, shift or hold behaviour under TAP control.

### Breakpoint comparator

![Breakpoint gate level](figures/23_breakpoint_gate.png)

Nine XNOR gates compare PC bits with breakpoint address bits. An AND tree combines equality, enable, skip and halted conditions.

---

## Verification

![Verification graph](figures/07_verification_graph.png)

Verified results include:

| Check | Result |
|---|---|
| Unit testbenches | 4/4 PASS |
| Local conformance programs | 12/12 PASS |
| Retired instructions matched golden model | 206 |
| ALU operand/opcode checks | 80,000 |
| `sample01_multiply` | 13 × 7 = 91 = `0x5B` |
| `sample02_popcount` | popcount(`0xB7`) = 6 |
| JTAG IDCODE | `0x44534438` |
| Breakpoint test | PC `0x002` verified |

Three sentences that summarize verification:

> Every ordinary instruction completes in exactly one clock cycle.

> Carry equal to one after a subtraction means no borrow.

> 206 retired instructions matched the golden model, field by field.

---

## Yosys synthesis

Real Yosys synthesis was performed on the RTL.

### Generic synthesis

![Generic synthesis cells](figures/synth_generic_cells.png)

| Design | Generic cells |
|---|---:|
| `dsd8_cpu` wrapper | 5,399 |
| `dsd8_cpu_impl` | 6,131 |
| `dsd8_debug_tap` | 361 |
| `dsd8_top` programmed ROM | 5,513 |
| `dsd8_debug_top` programmed ROM | 6,734 |

The debug overhead is mainly shadow registers, trace storage, synchronizers, breakpoint logic and execution gating — not only the TAP itself.

### Module synthesis

![Module synthesis](figures/synth_modules.png)

| Module | Generic cells |
|---|---:|
| `data_memory` | 4,648 |
| `alu` | 266 |
| `register_file` | 207 |
| `control_unit` | 108 |
| `io_bus` | 80 |
| `prog_counter` | 38 |
| `flags_reg` | 4 |
| `instr_decoder` | 0 |

Data memory dominates generic logic because asynchronous-read memory is implemented with many flip-flops and multiplexers.

### Clear hierarchy

![Clear hierarchy](figures/synth_hierarchy_clear_fullpage.png)

---

## Xilinx 7-series FPGA mapping

![Xilinx XC7 mapping](figures/synth_xilinx_xc7.png)

Yosys `synth_xilinx -family xc7` results with programmed sample01 ROM:

| Result | Normal top | Debug top |
|---|---:|---:|
| Total primitive cells | 560 | 1,576 |
| LUT1–LUT6 | 245 | 499 |
| Flip-flops | 103 | 500 |
| CARRY4 | 9 | 11 |
| RAM256X1S | 8 | 8 |

### FPGA family comparison

![FPGA families](figures/synth_fpga_families.png)

| Family | Debug-top cells |
|---|---:|
| Xilinx XC7 | 1,576 |
| Lattice ECP5 | 3,175 |
| Lattice iCE40 | 5,230 |

Primitive counts across families are not directly comparable because LUT sizes and RAM primitives differ.

> **FPGA note:** GDSII cannot be burned into an FPGA. A Xilinx board needs a `.bit` bitstream generated for the exact FPGA part, board and pin assignment.

---

## SKY130 ASIC flow and GDSII

The design was also taken through an open-source ASIC flow:

```text
Verilog RTL
   ↓ Yosys
SKY130 standard-cell netlist
   ↓ OpenROAD
Floorplan → Placement → CTS → Routing
   ↓ DEF-to-GDS merge
GDSII layout
```

### SKY130 synthesis results

| Result | Value |
|---|---:|
| Standard cells | 8,518 |
| Cell area | 109,367 µm² |
| Sequential area | 75,392 µm² |
| Sequential percentage | 68.93% |
| Flip-flops | 2,548 |

### Place-and-route results

| Result | Value |
|---|---:|
| Die size | 779.485 µm × 779.485 µm |
| Design area | 123,664 µm² |
| Utilization | 23% |
| Routed wire length | 748,043 µm |
| Vias | 80,562 |
| Detailed-route DRC violations | 0 |
| Estimated power | 3.90 mW |
| CLK setup slack at 50 ns | +40.78 ns |
| TCK setup slack at 100 ns | +88.47 ns |

### Full GDSII layout

![GDSII layout](figures/gds_layout_full.jpg)

### Metal layers

![GDSII metals](figures/gds_layout_metals.jpg)

### Layout zoom

![GDSII zoom](figures/gds_layout_zoom.jpg)

The generated layout file is:

```text
synthesis_gdsii/dsd8_debug_top.gds
```

No signoff DRC/LVS claim is made. The reported zero violations are from OpenROAD detailed routing.

---

## Repository structure

```text
.
├── rtl/
│   ├── alu.v
│   ├── control_unit.v
│   ├── data_memory.v
│   ├── dsd8_cpu.v
│   ├── dsd8_debug_tap.v
│   ├── dsd8_debug_top.v
│   ├── dsd8_top.v
│   ├── flags_reg.v
│   ├── instr_decoder.v
│   ├── instr_memory.v
│   ├── io_bus.v
│   ├── prog_counter.v
│   └── register_file.v
├── tb/
├── programs/
├── figures/
├── synthesis_gdsii/
├── docs/
└── README.md
```

> Adjust folder names above if your GitHub repository uses a different structure. The image links in this README expect a `figures/` folder at repository root.

---

## How to run

### Simulation

Typical Icarus Verilog flow:

```bash
iverilog -g2012 -o sim.out rtl/*.v tb/<testbench>.v
vvp sim.out
```

Open generated VCD files with GTKWave:

```bash
gtkwave <waveform>.vcd
```

### Yosys generic synthesis

```bash
yosys -p "read_verilog rtl/*.v; hierarchy -top dsd8_debug_top; synth -flatten; stat"
```

### Yosys Xilinx 7-series synthesis

```bash
yosys -p "read_verilog rtl/*.v; hierarchy -top dsd8_debug_top; synth_xilinx -family xc7; stat"
```

> The original simulation instruction memory uses `$value$plusargs`, which is not directly synthesizable. For synthesis, use a programmed ROM variant or black-box ROM variant as described in the full report.

---

## Honest limits

This project is intentionally honest about what is implemented:

- JTAG-style TAP debug, **not full IEEE 1149.1 boundary scan**
- No boundary-scan cells
- No EXTEST, SAMPLE or PRELOAD
- No BYPASS register
- No TRST pin
- IDCODE is project-defined, not JEDEC-assigned
- TAP and CPU debug halves were tested separately; wired debug top needs dedicated board-level testing
- Multi-bit clock-domain crossing uses synchronizers but not a full handshake protocol
- FPGA `.bit` file requires exact board, part and pinout
- GDSII is ASIC layout, not FPGA programming file
- No signoff DRC/LVS claim
- Local 12-program suite is not an official 40-program suite

These limits do not reduce the educational value. They define the correct next steps for a production version.

---

## Full report

The complete report contains detailed explanations, diagrams, waveforms, gate-level logic, synthesis results, GDSII layout pictures and viva questions.

Recommended repository location:

```text
docs/DSD8_Best_Report_JTAG_Focused.pdf
```

Report highlights:

- Team and delegation of tasks
- Core architecture
- Instruction set and timing
- JTAG background and technology
- How JTAG is converted into 4 pins
- TAP architecture and modules
- Capture-shift-update
- CONTROL, STATUS, REG_READ and TRACE_READ
- Halt, step, breakpoint and trace
- Real green GTKWave-style waveforms
- Gate-level logic
- Verification
- Yosys synthesis
- Xilinx 7-series mapping
- SKY130 ASIC flow
- GDSII layout
- Honest limits and future work

---

## References

1. IEEE Std 1149.1, *Standard Test Access Port and Boundary-Scan Architecture*.
2. Yosys Open Synthesis Suite documentation.
3. OpenROAD documentation.
4. SKY130 PDK documentation.
5. GTKWave documentation.
6. Xilinx 7-series FPGA documentation.

---

## One-sentence viva answer

> **JTAG is summed up in four pins because TCK provides timing, TMS provides state context, TDI carries serial input, TDO carries serial output, and capture-shift-update converts parallel internal registers into serial communication.**

---

## License

Add your preferred license here, for example MIT License, if the team agrees to open-source reuse.
