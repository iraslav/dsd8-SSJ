# DSD-8: 8-bit Harvard Microprocessor with JTAG Debug TAP

**DSD-8** is an 8-bit Harvard-architecture microprocessor written in Verilog-2005 for the Digital System Design course at **Sukkur IBA University** (Supervisor: **Dr. Asim Samejo**). It features 16-bit fixed-width instructions, eight 8-bit general-purpose registers (`R0`–`R7`), a single-cycle execution core with multi-cycle I/O wait support, and an optional 4-wire JTAG-style debug Test Access Port (TAP).

---

## Team & Module Ownership

<table align="center">
  <tr>
    <td align="center" width="260">
      <img src="assets/sayed-ahmed-ali-shah.jpg" alt="Sayed Ahmed Ali Shah" width="180"><br>
      <b>Sayed Ahmed Ali Shah</b><br>133-23-0032<br>Datapath
    </td>
    <td align="center" width="260">
      <img src="assets/jai-kumar.jpg" alt="Jai Kumar" width="180"><br>
      <b>Jai Kumar</b><br>133-23-0027<br>Control &amp; System Integration
    </td>
    <td align="center" width="260">
      <img src="assets/sagar-ali.jpg" alt="Sagar Ali" width="180"><br>
      <b>Sagar Ali</b><br>133-23-0008<br>JTAG Debugger, Tools &amp; CI
    </td>
  </tr>
</table>

| Contributor | RTL Modules | Verification & Tooling |
|---|---|---|
| **Sayed Ahmed Ali Shah** | `alu.v`, `register_file.v`, `flags_reg.v`, `prog_counter.v`, `data_memory.v` | `tb_alu_example.v`, `scripts/run_unit_tests.py`, arithmetic/shift/memory conformance tests |
| **Jai Kumar** | `control_unit.v`, `instr_decoder.v`, `instr_memory.v`, `dsd8_cpu.v`, `io_bus.v`, `dsd8_top.v` | `tb_dsd8.v`, `sim/peripherals.v`, branch/jump/I/O conformance tests, `Makefile` |
| **Sagar Ali** | `dsd8_cpu_impl.v`, `dsd8_debug_tap.v`, `dsd8_debug_top.v` | `tools/dsd8asm.py`, `tools/dsd8sim.py`, `tb_debug_tap.v`, `scripts/run_conformance.py`, `scripts/lint.sh` |

---

## Architecture Overview

![DSD-8 Hardware Architecture](assets/dsd8_architecture.jpg)

| Feature | Specification |
|---|---|
| **Architecture** | 8-bit Harvard (separate instruction ROM and data RAM), hard-wired control |
| **Instruction Width** | 16-bit fixed length |
| **Register File** | `R0`–`R7` (8 × 8-bit, 2 combinational read ports, 1 synchronous write port, `R0` is general-purpose) |
| **Flags** | `Z` (Zero), `N` (Negative), `C` (Carry / No-Borrow), `V` (Signed Overflow) |
| **Program Counter** | 9-bit (`0x000`–`0x1FF`, wraps on overflow) |
| **Instruction Memory** | 512 × 16-bit ROM loaded via `$readmemh` (`IMAGE` parameter or `+IMAGE=<path>`) |
| **Data Memory** | 256 × 8-bit RAM, register-indirect addressing, initialized to `0x00` |
| **Clock & Reset** | Single rising-edge `clk`, synchronous active-low `rst_n` |
| **CPI** | 1 cycle for all non-I/O instructions; ≥ 2 cycles for `IN` / `OUT` depending on `io_ready` |

### Control Unit FSM

```mermaid
stateDiagram-v2
    [*] --> RUN : rst_n = 0
    RUN --> RUN : ordinary instruction (pc_en=1, retire=1)
    RUN --> IO_WAIT : opcode == 0xE (IN / OUT)
    RUN --> STOPPED : opcode == 0xF (HLT)
    IO_WAIT --> IO_WAIT : io_ready == 0 (stall)
    IO_WAIT --> RUN : io_ready == 1 (pc_en=1, retire=1)
    STOPPED --> STOPPED : halted = 1 (until reset)
```

---

## Instruction Set Architecture (ISA)

All instructions are 16 bits wide (`instr[15:12]` = `opcode`):

| Opcode | Mnemonic | Format / Operands | Operation | Flags Updated |
| :---: | :--- | :--- | :--- | :---: |
| `0x0` | `NOP` | — | No operation | — |
| `0x1` | `LDI` | `Rd, imm8` | `Rd <= imm8` | — |
| `0x2` | `LD` | `Rd, [Rs1]` | `Rd <= DMEM[Rs1]` | — |
| `0x3` | `ST` | `[Rs1], Rd` | `DMEM[Rs1] <= Rd` | — |
| `0x4` | `ADD` | `Rd, Rs1, Rs2` | `Rd <= Rs1 + Rs2` | `Z N C V` |
| `0x5` | `SUB` | `Rd, Rs1, Rs2` | `Rd <= Rs1 - Rs2` | `Z N C V` |
| `0x6` | `AND` | `Rd, Rs1, Rs2` | `Rd <= Rs1 & Rs2` | `Z N C V` |
| `0x7` | `OR` | `Rd, Rs1, Rs2` | `Rd <= Rs1 \| Rs2` | `Z N C V` |
| `0x8` | `XOR` | `Rd, Rs1, Rs2` | `Rd <= Rs1 ^ Rs2` | `Z N C V` |
| `0x9` | `SHL` | `Rd, Rs1` | `Rd <= {Rs1[6:0], 0}`, `C <= Rs1[7]` | `Z N C V` |
| `0xA` | `SHR` | `Rd, Rs1` | `Rd <= {0, Rs1[7:1]}`, `C <= Rs1[0]` | `Z N C V` |
| `0xB` | `CMP` | `Rs1, Rs2` | Compute `Rs1 - Rs2` (discard result) | `Z N C V` |
| `0xC` | `JMP` | `addr9` | `PC <= addr9` | — |
| `0xD` | `Bcc` | `cond[2:0], addr9` | If `cond` true: `PC <= addr9` (`BEQ/BNE/BCS/BCC/BMI/BPL/BVS/BVC`) | — |
| `0xE` | `IN` / `OUT` | `Rd, port` / `port, Rd` | `instr[8]=0`: `Rd <= IO[port]`; `instr[8]=1`: `IO[port] <= Rd` | — |
| `0xF` | `HLT` | — | Enter `STOPPED` state (`halted <= 1`) | — |

---

## I/O Port Map (`io_bus.v` & `sim/peripherals.v`)

Ports `0x00`–`0x1F` are decoded in `rtl/io_bus.v` (zero wait states); ports `0x20`–`0xFF` are forwarded to `sim/peripherals.v` in simulation (and tied ready/zero on the board tops `dsd8_top` and `dsd8_debug_top`).

| Port | Name | Dir | Behavior |
| :---: | :--- | :---: | :--- |
| `0x00` | `SWITCHES` | R | Returns `switches[7:0]` |
| `0x01` | `BUTTONS` | R | Returns `{3'b000, buttons[4:0]}` |
| `0x02` | `LEDS` | W | Drives `leds[7:0]` |
| `0x10` | `SEG_VALUE` | W | Low nibble decoded to 7-segment `seg[6:0]` |
| `0x11` | `SEG_ENABLE` | W | Active-low digit anodes `an = ~seg_enable[3:0]` |
| `0x20` | `UART_TX` | W | Simulation UART transmit (ready immediately) |
| `0x21` | `UART_RX` | R | Simulation UART receive (`0x00` when empty) |
| `0x22` | `UART_STATUS` | R | Simulation UART status (`0x00`) |
| `0x30` | `TIMER_COUNT` | R | Free-running 8-bit timer value |
| `0x31` | `TIMER_CTRL` | W | Bit 0: enable, Bit 1: clear count |
| `0x40` | `SLOW_ECHO` | R/W | Echoes last written byte; holds `io_ready` low for 0–7 cycles |
| Other | Unmapped | R/W | Reads `0x00`, writes ignored, never stalls |

---

## Built-in JTAG-Style Debug TAP (`dsd8_debug_tap` & `dsd8_debug_top`)

![DSD-8 JTAG Debug TAP & CDC](assets/dsd8_jtag_tap.jpg)

`dsd8_debug_top` exposes a 4-wire JTAG-style serial debug port (`tck`, `tms`, `tdi`, `tdo`) connected to `dsd8_debug_tap` and `dsd8_cpu_impl`. The standard `dsd8_top` wrapper ties all debug inputs inactive so synthesis strips debug logic when not needed.

> **Scope vs. IEEE 1149.1:** `dsd8_debug_tap` implements the standard 16-state IEEE 1149.1 TAP controller FSM, a 4-bit Instruction Register (`IR`), 32-bit Data Registers (`DR`), and a 1-bit `BYPASS` path for unknown IR opcodes. It is an internal core-debug TAP (no `TRST*` pin and no boundary-scan cells).

### TAP Instruction Register (4-bit, LSB-first)

| IR Code | Name | Data Register (32-bit, LSB-first) |
| :---: | :--- | :--- |
| `4'h1` | `IDCODE` | `0x4453_4438` (`"DSD8"`) — also default IR after reset |
| `4'h2` | `CONTROL` | Run control, breakpoint config, and read-index selectors |
| `4'h3` | `STATUS` | `{2'b00, debug_halted, debug_flags[3:0], debug_pc[8:0], debug_ir[15:0]}` |
| `4'h4` | `REG_READ` | `{24'h000000, debug_reg_data[7:0]}` (register selected by `CONTROL[14:12]`) |
| `4'h5` | `TRACE_READ` | `{3'b000, retire_pc[8:0], retire_ir[15:0], retire_flags[3:0]}` (index `CONTROL[17:15]`, `0` = newest) |
| Other | `BYPASS` | 1-bit shift-through (`tdi -> dr_shift[0] -> tdo`) |

### `CONTROL` Data Register Layout (32-bit)

| Bits | Field | Description |
| :---: | :--- | :--- |
| `[1:0]` | `cmd` | `00`: no-op (update selectors only) · `01`: **HALT** · `10`: **STEP** (1 instruction) · `11`: **RUN** |
| `[2]` | `break_enable` | `1` enables the hardware PC breakpoint |
| `[11:3]` | `break_addr` | 9-bit PC address for hardware breakpoint |
| `[14:12]` | `reg_addr` | Register index `0`–`7` (`R0`–`R7`) for `REG_READ` |
| `[17:15]` | `trace_index` | Trace buffer offset `0`–`7` (`0` = most recently retired instruction) for `TRACE_READ` |
| `[31:18]` | Reserved | Write `0` |

### Clock-Domain Crossing & Execution Control

- **TCK → `clk`**: `halt`, `step` (toggle), `run` (toggle), `break_enable`, and `break_addr[8:0]` pass through 2-flop synchronizers (`*_meta` / `*_sync`) in `dsd8_cpu_impl`. A 2-cycle equality check (`debug_break_addr_meta == debug_break_addr_sync`) prevents torn multi-bit breakpoint comparisons.
- **Resuming from breakpoints**: Both `STEP` and `RUN` use toggle-based edge detection in the `clk` domain and set `breakpoint_skip` for one instruction so execution cleanly steps past or resumes from an active breakpoint.
- **Observation (`clk` → TCK)**: Halt the CPU before scanning `STATUS`, `REG_READ`, or `TRACE_READ` so `clk`-domain values are stable during `CAPTURE_DR`.
- **Reset requirement**: `dsd8_debug_tap` uses synchronous reset on `posedge tck`, so `tck` must toggle while `rst_n` is low (or drive `TMS = 1` for 5 `tck` cycles to enter `TEST_LOGIC_RESET`).

---

## Verification & Tooling

```mermaid
flowchart LR
    ASM["tests/conformance/*.asm"] --> ASM_PY["tools/dsd8asm.py"]
    ASM_PY --> HEX[".hex image"]
    HEX --> SIM_PY["tools/dsd8sim.py (Golden Model)"]
    HEX --> RTL_TB["tb/tb_dsd8.v (Icarus Verilog)"]
    SIM_PY --> GOLD["*.gold.trace"]
    RTL_TB --> DUT["*.dut.trace"]
    GOLD --> DIFF["scripts/run_conformance.py"]
    DUT --> DIFF
```

### Prerequisites

- **Icarus Verilog** (`iverilog`, `vvp`)
- **Verilator** (`verilator` for static lint)
- **Python 3**

### Commands

Run from inside `dsd8-SSJ/`:

```bash
make lint          # Verilator --lint-only -Wall on dsd8_top and dsd8_debug_top
make test          # Unit testbenches (tb_alu_example, tb_io_stall, tb_debug_tap, tb_debug_cpu)
make conformance   # 12/12 assembly programs vs golden simulator (tools/dsd8sim.py)
make all           # Run lint + test + conformance
make waveform PROGRAM=sample01_multiply   # Generate VCD under build/waveforms/
```

---

## Repository Structure

```text
dsd8-SSJ/
├── rtl/            # Synthesizable Verilog-2005 RTL (core, memories, I/O bus, debug TAP)
├── sim/            # Behavioral peripheral models (UART, timer, SLOW_ECHO)
├── tb/             # Unit testbenches and conformance harness (tb_dsd8.v)
├── tests/          # Conformance assembly programs (.asm)
├── tools/          # Two-pass assembler (dsd8asm.py) and golden ISA simulator (dsd8sim.py)
├── scripts/        # Lint, unit-test, and conformance runners
├── docs/           # Architecture diagrams and debugger design notes
├── assets/         # Architecture/JTAG diagrams and team photos
└── Makefile        # Top-level lint, test, conformance, and waveform targets
```
