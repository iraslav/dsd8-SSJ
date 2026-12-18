# DSD-8: 8-bit Harvard Microprocessor with Lightweight JTAG Debug TAP

**Technical Design & Verification Report**

| Field | Details |
|---|---|
| **Project** | DSD-8 — 8-bit Harvard Microprocessor with Built-in JTAG-Style Debug TAP |
| **Course** | Digital System Design (DSD) |
| **Institution** | Sukkur IBA University |
| **Supervisor** | Dr. Asim Samejo |
| **Verification Status** | Verilator Lint Clean · 4/4 Unit Tests Pass · 12/12 Conformance Tests Pass |

---

## Team & Module Ownership

<table align="center">
  <tr>
    <td align="center" width="260">
      <img src="assets/sayed-ahmed-ali-shah.jpg" alt="Sayed Ahmed Ali Shah" width="180"><br>
      <b>Sayed Ahmed Ali Shah</b><br>133-23-0032<br>Datapath Architecture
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

| Contributor | RTL Modules Owned | Verification & Tooling Owned |
|---|---|---|
| **Sayed Ahmed Ali Shah** (`133-23-0032`) | `alu.v`, `register_file.v`, `flags_reg.v`, `prog_counter.v`, `data_memory.v` | `tb_alu_example.v`, `scripts/run_unit_tests.py`, arithmetic/shift/memory conformance cases |
| **Jai Kumar** (`133-23-0027`) | `control_unit.v`, `instr_decoder.v`, `instr_memory.v`, `dsd8_cpu.v`, `io_bus.v`, `dsd8_top.v` | `tb_dsd8.v`, `sim/peripherals.v`, branch/jump/I/O conformance cases, `Makefile` |
| **Sagar Ali** (`133-23-0008`) | `dsd8_cpu_impl.v`, `dsd8_debug_tap.v`, `dsd8_debug_top.v` | `tools/dsd8asm.py`, `tools/dsd8sim.py`, `tb_debug_tap.v`, `tb_debug_cpu.v`, `scripts/run_conformance.py`, `scripts/lint.sh` |

---

## Table of Contents

1. [Executive Summary](#1-executive-summary)
2. [Processor Architecture & Module Breakdown](#2-processor-architecture--module-breakdown)
3. [Instruction Set Architecture (ISA)](#3-instruction-set-architecture-isa)
4. [Timing, Control FSM & Waveforms](#4-timing-control-fsm--waveforms)
5. [I/O Subsystem & Peripheral Map](#5-io-subsystem--peripheral-map)
6. [JTAG History, Background & Lightweight Debug TAP](#6-jtag-history-background--lightweight-debug-tap)
7. [Toolchain, Verification & Real Simulation Outputs](#7-toolchain-verification--real-simulation-outputs)
8. [Repository Structure & Usage](#8-repository-structure--usage)

---

## 1. Executive Summary

**DSD-8** is a synthesizable 8-bit **Harvard-architecture** microprocessor implemented in Verilog-2005. Instructions (`512 × 16-bit` ROM) and data (`256 × 8-bit` RAM) reside in separate address spaces, allowing single-cycle fetch, decode, execute, and writeback for all computational, memory, and control-flow instructions. Only `IN` and `OUT` instructions enter a multi-cycle `IO_WAIT` state to accommodate variable-latency peripherals via an `io_ready` handshake.

To support hardware bring-up without modifying the ISA or breaking the frozen course conformance interface (`dsd8_cpu`), the processor integrates an optional **lightweight 4-wire JTAG-style Debug TAP** (`dsd8_debug_tap` + `dsd8_debug_top`). It provides non-intrusive halt, single-step, continuous run, a 9-bit hardware PC breakpoint, live status/register inspection, and an 8-entry retired-instruction trace buffer across an asynchronous `TCK ↔ clk` clock-domain boundary.

| Parameter | Specification |
|---|---|
| **Architecture** | 8-bit Harvard, fixed 16-bit instruction word, hard-wired control |
| **General Registers** | `R0`–`R7` (8 × 8-bit; `R0` is a true general-purpose register) |
| **Architectural Flags** | `Z` (Zero), `N` (Negative), `C` (Carry / No-Borrow), `V` (Signed Overflow) |
| **Instruction Memory** | 512 × 16-bit ROM (`0x000`–`0x1FF`), 9-bit Program Counter |
| **Data Memory** | 256 × 8-bit RAM (`0x00`–`0xFF`), register-indirect addressing |
| **I/O Address Space** | 256 ports (`0x00`–`0xFF`), memory-mapped board I/O + simulation peripherals |
| **Clock & Reset** | Rising-edge `clk`, synchronous active-low `rst_n` |
| **Execution Timing** | 1 cycle per non-I/O instruction; ≥ 2 cycles per `IN` / `OUT` |

---

## 2. Processor Architecture & Module Breakdown

![DSD-8 Hardware Architecture](assets/dsd8_architecture.jpg)

### System Hierarchy

```mermaid
flowchart TB
    TOP["dsd8_top / dsd8_debug_top"] --> IMEM["instr_memory (512x16 ROM)"]
    TOP --> CPU_WRAP["dsd8_cpu (frozen wrapper) / dsd8_cpu_impl"]
    TOP --> IOBUS["io_bus (port decode & ready mux)"]
    TOP -.->|"optional in dsd8_debug_top"| TAP["dsd8_debug_tap (TCK domain)"]

    CPU_WRAP --> PC["prog_counter (9-bit)"]
    CPU_WRAP --> DEC["instr_decoder"]
    CPU_WRAP --> RF["register_file (8x8, 2R1W)"]
    CPU_WRAP --> ALU["alu (8-bit + ZNCV)"]
    CPU_WRAP --> FLG["flags_reg (4-bit)"]
    CPU_WRAP --> DMEM["data_memory (256x8 RAM)"]
    CPU_WRAP --> CU["control_unit (FSM)"]
```

### RTL Module Summary

| Module | File | Role & Key Design Details |
|---|---|---|
| **Program Counter** | `rtl/prog_counter.v` | 9-bit synchronous register; resets to `9'h000`, increments `pc + 1` when `pc_en && !pc_load`, loads `addr9` on `JMP` / taken `Bcc`, holds when `pc_en == 0`. |
| **Instruction Memory** | `rtl/instr_memory.v` | 512 × 16-bit ROM initialized via `$readmemh` (`IMAGE` parameter or `+IMAGE=` runtime plusarg) with combinational read. |
| **Instruction Decoder** | `rtl/instr_decoder.v` | Purely combinational field extractor (`opcode`, `rd`, `rs1`, `rs2`, `imm8`, `addr9`, `cond`, `port`, `io_dir`) without opcode-dependent gating. |
| **Register File** | `rtl/register_file.v` | 8 × 8-bit array (`R0`–`R7`), two combinational read ports (`ra1`, `ra2`), one synchronous write port (`we`, `wa`, `wd`). Cleared to `0x00` on reset; no write-through forwarding (reads return old value on same-cycle write). |
| **ALU** | `rtl/alu.v` | Combinational 8-bit unit supporting `ADD`, `SUB`, `AND`, `OR`, `XOR`, `SHL`, `SHR`, `CMP`. Uses 9-bit extended arithmetic for exact `C` (carry / no-borrow) and `V` (signed overflow). |
| **Flags Register** | `rtl/flags_reg.v` | 4-bit `{Z, N, C, V}` register updated only when `flags_we` is asserted (the 8 ALU/CMP instructions). `LD`, `LDI`, `IN`, and branches preserve flags. |
| **Data Memory** | `rtl/data_memory.v` | 256 × 8-bit RAM initialized to `0x00`, combinational read, synchronous write on `posedge clk` when `we == 1`. |
| **Control Unit** | `rtl/control_unit.v` | Hard-wired 3-state FSM (`RUN`, `IO_WAIT`, `STOPPED`) that evaluates branch conditions (`branch_taken`) and generates `pc_en`, `pc_load`, `rf_we`, `mem_we`, `io_rd`, `io_wr`, `flags_we`, `wb_sel`, `halted`, and `retire`. |
| **I/O Bus** | `rtl/io_bus.v` | Decodes `io_port[7:0]`: handles board ports `0x00`–`0x1F` in 0 wait states and forwards `0x20`–`0xFF` to external/simulation peripherals with `io_ready` stall propagation. |
| **Core Implementation** | `rtl/dsd8_cpu_impl.v` | Integrates datapath, control, retirement trace outputs, 2-flop debug CDC synchronizers, execution gating (`execution_enable`), breakpoint comparator, shadow register array, and 8-entry circular trace buffer. |
| **Frozen Wrapper** | `rtl/dsd8_cpu.v` | Exposes the exact conformance/harness port list and ties all debug ports inactive so non-debug synthesis removes debug hardware. |
| **Board Tops** | `rtl/dsd8_top.v`, `rtl/dsd8_debug_top.v` | Top-level FPGA/board integrations including 7-segment hex-to-cathode decoder and active-low digit anode drivers (`an = ~seg_enable[3:0]`). |

---

## 3. Instruction Set Architecture (ISA)

### Instruction Formats (16-bit)

```text
15  12 11   9 8   6 5   3 2   0
+-----+------+-----+-----+-----+
| op  |  rd  | rs1 | rs2 | 000 |  R3: ADD, SUB, AND, OR, XOR
| op  |  rd  | rs1 | 000 | 000 |  R2: SHL, SHR
| op  | 000  | rs1 | rs2 | 000 |  R2CMP: CMP
| op  |  rd  |      imm8       |  I: LDI
| op  |  rd  | rs1 | 000 | 000 |  M_LD: LD Rd, [Rs1]
| op  |  rd  | rs1 | 000 | 000 |  M_ST: ST [Rs1], Rd  (ra2 mux selects rd)
| op  | 000  |      addr9      |  J: JMP addr9
| op  | cond |      addr9      |  Bcc: Branch on condition
| op  |  rd  |d|    port8      |  P_IN / P_OUT: d=IR[8] (0=IN, 1=OUT)
+-----+------+-----+-----+-----+
```

### Complete Opcode Table

| Opcode | Mnemonic | Syntax | Semantics | Flags |
| :---: | :--- | :--- | :--- | :---: |
| `0x0` | `NOP` | `NOP` | Advance `PC <= PC + 1` | — |
| `0x1` | `LDI` | `LDI Rd, imm8` | `Rd <= imm8` | — |
| `0x2` | `LD` | `LD Rd, [Rs1]` | `Rd <= DMEM[Rs1]` | — |
| `0x3` | `ST` | `ST [Rs1], Rd` | `DMEM[Rs1] <= Rd` | — |
| `0x4` | `ADD` | `ADD Rd, Rs1, Rs2` | `Rd <= Rs1 + Rs2` | `Z N C V` |
| `0x5` | `SUB` | `SUB Rd, Rs1, Rs2` | `Rd <= Rs1 - Rs2` | `Z N C V` |
| `0x6` | `AND` | `AND Rd, Rs1, Rs2` | `Rd <= Rs1 & Rs2` | `Z N C V` |
| `0x7` | `OR` | `OR Rd, Rs1, Rs2` | `Rd <= Rs1 \| Rs2` | `Z N C V` |
| `0x8` | `XOR` | `XOR Rd, Rs1, Rs2` | `Rd <= Rs1 ^ Rs2` | `Z N C V` |
| `0x9` | `SHL` | `SHL Rd, Rs1` | `Rd <= {Rs1[6:0], 1'b0}`, `C <= Rs1[7]` | `Z N C V` |
| `0xA` | `SHR` | `SHR Rd, Rs1` | `Rd <= {1'b0, Rs1[7:1]}`, `C <= Rs1[0]` | `Z N C V` |
| `0xB` | `CMP` | `CMP Rs1, Rs2` | Compute `Rs1 - Rs2` (result discarded) | `Z N C V` |
| `0xC` | `JMP` | `JMP addr9` | `PC <= addr9` | — |
| `0xD` | `Bcc` | `Bcc addr9` | If `cond` satisfied: `PC <= addr9`, else `PC + 1` | — |
| `0xE` | `IN`/`OUT` | `IN Rd, port` / `OUT port, Rd` | `IR[8]=0`: `Rd <= IO[port]`; `IR[8]=1`: `IO[port] <= Rd` | — |
| `0xF` | `HLT` | `HLT` | Enter `STOPPED` state, assert `halted = 1` | — |

### Branch Condition Codes (`opcode = 0xD`)

| `cond[2:0]` | Mnemonic | Condition | Meaning |
| :---: | :--- | :--- | :--- |
| `3'b000` | `BEQ` | `Z == 1` | Equal / Zero |
| `3'b001` | `BNE` | `Z == 0` | Not Equal / Non-Zero |
| `3'b010` | `BCS` | `C == 1` | Carry Set / Unsigned `>=` |
| `3'b011` | `BCC` | `C == 0` | Carry Clear / Unsigned `<` |
| `3'b100` | `BMI` | `N == 1` | Minus / Negative |
| `3'b101` | `BPL` | `N == 0` | Plus / Non-Negative |
| `3'b110` | `BVS` | `V == 1` | Signed Overflow Set |
| `3'b111` | `BVC` | `V == 0` | Signed Overflow Clear |

---

## 4. Timing, Control FSM & Waveforms

### Control Unit FSM

```mermaid
stateDiagram-v2
    [*] --> RUN : !rst_n
    RUN --> RUN : ordinary instruction (pc_en=1, retire=1)
    RUN --> IO_WAIT : opcode == 0xE (IN / OUT)
    RUN --> STOPPED : opcode == 0xF (HLT)
    IO_WAIT --> IO_WAIT : io_ready == 0 (stall PC)
    IO_WAIT --> RUN : io_ready == 1 (pc_en=1, retire=1)
    STOPPED --> STOPPED : halted = 1 (requires rst_n)
```

### Timing & Waveform Behavior

![DSD-8 Digital Timing Waveforms](assets/dsd8_waveforms.jpg)

1. **Single-Cycle Execution (`RUN` state)**:
   - On `posedge clk`, `pc` indexes `instr_memory` combinationally. `instr_decoder`, `register_file` read ports, `alu`, and `control_unit` settle within the same cycle.
   - At the next `posedge clk`, `register_file`, `flags_reg`, `data_memory`, and `prog_counter` commit simultaneously, and `retire` pulses for 1 cycle.
2. **Multi-Cycle I/O Stall (`IO_WAIT` state)**:
   - When `opcode == 4'hE` is decoded in `RUN`, `pc_en` and `retire` stay low and the FSM transitions to `IO_WAIT`.
   - In `IO_WAIT`, `io_rd` (if `io_dir=0`) or `io_wr` (if `io_dir=1`) is asserted while `pc` holds steady. Once `io_ready` goes high, `retire` pulses for 1 cycle, `pc_en` advances `pc`, and the FSM returns to `RUN`.
3. **JTAG Debug Halt & Single-Step**:
   - Asserting `HALT` via the TAP propagates through the 2-flop synchronizer into `clk`, asserting `debug_stopped` and `debug_halted` while gating `execution_enable = 0`.
   - Each `STEP` toggles `debug_step_request`, clearing `debug_stopped` for exactly **one** `retire` pulse before re-halting.

---

## 5. I/O Subsystem & Peripheral Map

The CPU communicates over a 6-signal bus (`io_port`, `io_wdata`, `io_rdata`, `io_rd`, `io_wr`, `io_ready`). `rtl/io_bus.v` handles ports `0x00`–`0x1F` locally with zero wait states and forwards `0x20`–`0xFF` to `sim/peripherals.v` during simulation.

| Port | Name | Direction | Hardware / Simulation Behavior |
| :---: | :--- | :---: | :--- |
| `0x00` | `SWITCHES` | Read | Returns `switches[7:0]`; never stalls |
| `0x01` | `BUTTONS` | Read | Returns `{3'b000, buttons[4:0]}`; never stalls |
| `0x02` | `LEDS` | Write | Latches `io_wdata` into `leds[7:0]` on `io_wr && io_ready` |
| `0x10` | `SEG_VALUE` | Write | Latches `io_wdata`; low nibble drives 7-segment `seg[6:0]` |
| `0x11` | `SEG_ENABLE` | Write | Latches `io_wdata`; drives active-low `an = ~seg_enable[3:0]` |
| `0x20` | `UART_TX` | Write | Simulation UART transmit (accepted immediately) |
| `0x21` | `UART_RX` | Read | Simulation UART receive (`0x00` when idle) |
| `0x22` | `UART_STATUS` | Read | Simulation UART status (`0x00`) |
| `0x30` | `TIMER_COUNT` | Read | Returns free-running 8-bit timer counter |
| `0x31` | `TIMER_CTRL` | Write | Bit 0 = enable counter; Bit 1 = clear counter |
| `0x40` | `SLOW_ECHO` | Read / Write | Stores written byte and echoes it on read; holds `io_ready` low for 0–7 cycles |
| Other | Unmapped | Read / Write | Reads return `0x00`; writes are discarded; never stalls (`io_ready = 1`) |

---

## 6. JTAG History, Background & Lightweight Debug TAP

### 6.1 History & Background of JTAG (IEEE 1149.1)

In the mid-1980s, increasing IC pin counts, multi-layer PCBs, and surface-mount / BGA packaging made physical "bed-of-nails" in-circuit testing impractical. In 1985, a consortium of electronics companies formed the **Joint Test Action Group (JTAG)** to standardize a serial, minimal-pin test interface—ratified in 1990 as **IEEE Std 1149.1 (*Standard Test Access Port and Boundary-Scan Architecture*)**.

Originally created to shift test vectors through boundary-scan cells around IC I/O pads using just four dedicated pins (`TCK`, `TMS`, `TDI`, `TDO`), JTAG's **Test Access Port (TAP)** state machine quickly evolved into the universal on-chip debug transport used by modern processors (e.g., ARM CoreSight, RISC-V Debug Specification, and FPGA JTAG UARTs/ILAs).

### 6.2 How DSD-8's Lightweight JTAG TAP Is Derived & Designed

Rather than implementing full PCB boundary-scan chains, DSD-8 derives a **lightweight, core-debug JTAG TAP** (`rtl/dsd8_debug_tap.v`) directly from IEEE 1149.1:

| IEEE 1149.1 Feature | DSD-8 Lightweight Implementation | Design Rationale |
|---|---|---|
| **4-Wire Serial Interface** | `tck`, `tms`, `tdi`, `tdo` | Matches standard JTAG host probes with minimal pin overhead |
| **16-State TAP Controller FSM** | Full 16 states (`TEST_LOGIC_RESET` through `UPDATE_IR`) | 100% protocol-compatible with standard JTAG IR/DR scan walks (`5× TMS=1` resets FSM) |
| **Instruction Register (IR)** | 4-bit `ir_shift` / `current_ir` (LSB-first) | Compact encoding for 5 debug instructions (`0x1`–`0x5`) |
| **Data Register (DR)** | 32-bit `dr_shift` (LSB-first) | Uniform 32-bit scan frame for control, status, register, and trace readback |
| **`BYPASS` Register** | 1-bit `tdi -> dr_shift[0] -> tdo` for unknown IRs | Preserves JTAG chain compatibility for unrecognized IR opcodes |
| **Boundary-Scan & `TRST*`** | Omitted (uses system `rst_n` on `posedge tck` or `5× TMS=1`) | Eliminates pad-ring area overhead while keeping the core debuggable |

![DSD-8 16-State JTAG TAP FSM](assets/dsd8_jtag_fsm.jpg)

### 6.3 TAP Instruction & Data Registers

| IR Code | Name | Access | 32-bit Data Register Format (LSB-first) |
| :---: | :--- | :---: | :--- |
| `4'h1` | `IDCODE` | R | `0x4453_4438` (ASCII `"DSD8"`), also loaded into `current_ir` on reset |
| `4'h2` | `CONTROL` | R/W | `{14'h0000, trace_index[2:0], reg_addr[2:0], break_addr[8:0], break_enable, cmd[1:0]}` |
| `4'h3` | `STATUS` | R | `{2'b00, debug_halted, debug_flags[3:0], debug_pc[8:0], debug_ir[15:0]}` |
| `4'h4` | `REG_READ` | R | `{24'h000000, debug_reg_data[7:0]}` (selected by `CONTROL[14:12]`) |
| `4'h5` | `TRACE_READ` | R | `{3'b000, retire_pc[8:0], retire_ir[15:0], retire_flags[3:0]}` (selected by `CONTROL[17:15]`) |
| Other | `BYPASS` | R/W | 1-bit pass-through (`dr_shift[0] <= tdi`) |

#### `CONTROL` Register Bit-Fields (`IR = 4'h2`)

| Bits | Field | Function |
| :---: | :--- | :--- |
| `[1:0]` | `cmd` | `00`: no-op (apply selectors/breakpoint only) · `01`: **HALT** · `10`: **STEP** · `11`: **RUN** |
| `[2]` | `break_enable` | `1` enables the 9-bit hardware PC breakpoint |
| `[11:3]` | `break_addr` | Target 9-bit instruction address (`0x000`–`0x1FF`) |
| `[14:12]` | `reg_addr` | Selects `R0`–`R7` for `REG_READ` |
| `[17:15]` | `trace_index` | Selects history entry `0`–`7` (`0` = newest retired instruction) for `TRACE_READ` |
| `[31:18]` | Reserved | Write `0` |

### 6.4 Role in the Project & Clock-Domain Crossing (CDC)

![DSD-8 JTAG Debug TAP & CDC](assets/dsd8_jtag_tap.jpg)

1. **Zero-Impact Core Integration**: `dsd8_cpu` ties all debug inputs to `0`, so the conformance harness and non-debug `dsd8_top` remain untouched and synthesis trims away debug logic.
2. **Safe `TCK ↔ clk` Synchronization**:
   - Control signals (`halt`, `step`, `run`, `break_enable`, `break_addr[8:0]`) cross from `tck` into `clk` through 2-flop synchronizers (`*_meta` → `*_sync`) in `rtl/dsd8_cpu_impl.v`.
   - A 2-cycle stability check (`debug_break_addr_meta == debug_break_addr_sync`) prevents torn multi-bit breakpoint comparisons during asynchronous updates.
   - Both `STEP` and `RUN` toggle in `dsd8_debug_tap` and are edge-detected (`!=`) in `dsd8_cpu_impl`, setting `breakpoint_skip` so `RUN` or `STEP` can always resume past an active breakpoint.
3. **Non-Intrusive Observability**:
   - `execution_enable = rst_n && !debug_halt_sync && !debug_stopped && !breakpoint_hit` freezes `pc_en`, `rf_we`, `mem_we`, `io_rd`, `io_wr`, `io_ready`, and `retire` cleanly on instruction boundaries.
   - A shadow register copy (`debug_registers[0:7]`) and an 8-entry circular trace buffer (`trace_buffer[0:7]`) capture retired architectural state for inspection via `REG_READ` and `TRACE_READ`.

---

## 7. Toolchain, Verification & Real Simulation Outputs

### Verification Pipeline

```mermaid
flowchart LR
    ASM["tests/conformance/*.asm"] --> ASM_PY["tools/dsd8asm.py"]
    ASM_PY --> HEX[".hex image"]
    HEX --> SIM_PY["tools/dsd8sim.py (Golden ISA Model)"]
    HEX --> RTL_TB["tb/tb_dsd8.v (Icarus Verilog)"]
    SIM_PY --> GOLD["*.gold.trace"]
    RTL_TB --> DUT["*.dut.trace"]
    GOLD --> DIFF["scripts/run_conformance.py"]
    DUT --> DIFF
```

### Live `make all` Verification Output

Running `make all` inside `dsd8-SSJ/` executes static lint (`verilator --lint-only -Wall`), all 4 unit testbenches, and all 12 assembly conformance tests against the golden Python ISA model:

```text
./scripts/lint.sh
Linting rtl/*.v with: verilator --lint-only -Wall
lint: clean
python3 scripts/run_unit_tests.py

TESTBENCH                      RESULT
--------------------------------------------------
tb_alu_example.v               PASS
tb_debug_cpu.v                 PASS
tb_debug_tap.v                 PASS
tb_io_stall.v                  PASS
--------------------------------------------------
4 / 4 passed

python3 scripts/run_conformance.py

TEST                           RESULT
--------------------------------------------------
case03_arithmetic_edges        PASS
case04_branch_conditions       PASS
case05_shifts_and_cmp          PASS
case06_memory_roundtrip        PASS
case07_zero_memory             PASS
case08_io_and_registers        PASS
case09_io_wait                 PASS
case10_unmapped_io             PASS
case11_flags_preserved         PASS
case12_jump_and_logic          PASS
sample01_multiply              PASS
sample02_popcount              PASS
--------------------------------------------------
12 / 12 passed
```

### Real Trace Outputs

#### 1. `case09_io_wait.dut.trace` (Multi-Cycle `SLOW_ECHO` I/O Handshake)
Demonstrates `OUT 0x40, R1` stalling until `io_ready == 1`, followed by `IN R2, 0x40` reading back `0xA6` and `XOR R3, R1, R2` setting `Z = 1` (`flags = 1000`):

```text
0001 000 12a6 1 1 a6 0 00 00 0000
0002 001 e340 0 0 00 0 00 00 0000
0003 002 e440 1 2 a6 0 00 00 0000
0004 003 8650 1 3 00 0 00 00 1000
0005 004 f000 0 0 00 0 00 00 1000
```

#### 2. `sample01_multiply.dut.trace` (First 10 Retired Instructions: `13 × 7`)
Columns: `seq  pc  ir  rf_we  rf_addr  rf_data  mem_we  mem_addr  mem_data  flags(ZNCV)`

```text
0001 000 120d 1 1 0d 0 00 00 0000
0002 001 1407 1 2 07 0 00 00 0000
0003 002 1600 1 3 00 0 00 00 0000
0004 003 1801 1 4 01 0 00 00 0000
0005 004 1a00 1 5 00 0 00 00 0000
0006 005 b0a8 0 0 00 0 00 00 0010
0007 006 d00a 0 0 00 0 00 00 0010
0008 007 46c8 1 3 0d 0 00 00 0000
0009 008 54a0 1 2 06 0 00 00 0010
0010 009 c004 0 0 00 0 00 00 0010
```

---

## 8. Repository Structure & Usage

```text
dsd8-SSJ/
├── rtl/            # Synthesizable Verilog-2005 RTL (core, memories, I/O bus, JTAG TAP)
├── sim/            # Behavioral peripheral models (UART, timer, SLOW_ECHO)
├── tb/             # Unit testbenches (tb_*.v) and conformance harness (tb_dsd8.v)
├── tests/          # Conformance assembly programs (tests/conformance/*.asm)
├── tools/          # Two-pass assembler (dsd8asm.py) and golden ISA simulator (dsd8sim.py)
├── scripts/        # Lint, unit-test, and conformance runners
├── docs/           # Architecture diagrams and debugger design notes
├── assets/         # Architecture, JTAG, waveform, and team images
└── Makefile        # Top-level lint, test, conformance, and waveform targets
```

### Build & Simulation Commands

```bash
cd dsd8-SSJ
make lint                                   # Run Verilator --lint-only -Wall
make test                                   # Run all 4 unit testbenches
make conformance                            # Run all 12 conformance programs
make all                                    # Run lint + test + conformance
make waveform PROGRAM=sample01_multiply     # Generate VCD at build/waveforms/sample01_multiply.vcd
```
