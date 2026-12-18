# DSD-8 Processor — Team SSJ (Sukkur IBA University)

**An 8-bit Harvard microprocessor in Verilog-2005, extended with a lightweight 4-wire JTAG-style educational debug TAP**

Digital System Design · End-of-Semester Project · Sukkur IBA University · Supervisor: **Dr. Asim Samejo**

![DSD-8 System Architecture](assets/dsd8_architecture.jpg)

The CPU core sits at the center of a Harvard memory architecture (`512 × 16-bit` instruction ROM and `256 × 8-bit` data RAM). The board-facing design implements switches, buttons, LEDs, and seven-segment outputs through `io_bus`; UART, timer, and `SLOW_ECHO` are behavioral peripherals supplied only by `sim/peripherals.v` for simulation. The optional `dsd8_debug_top` adds a **JTAG-style educational debug TAP** (`dsd8_debug_tap` + `dsd8_debug_top`) across an asynchronous `TCK ↔ clk` clock-domain boundary without altering the ISA or the frozen conformance interface (`dsd8_cpu`).

---

## Project status at a glance

Every row below reports a verified result from running the repository's scripts on this codebase (`dsd8-SSJ`).

| Item | Command | Result | Evidence |
|---|---|---|---|
| **Static Lint** | `make lint` | **Clean** (0 warnings on `dsd8_top` & `dsd8_debug_top`) | Verilator `--lint-only -Wall` (`scripts/lint.sh`) |
| **Unit Testbenches** | `make test` | **5 / 5 PASS** (`tb_alu_example`, `tb_io_stall`, `tb_debug_tap`, `tb_debug_cpu`, `tb_debug_breakpoint_cdc`) | Icarus Verilog (`scripts/run_unit_tests.py`) |
| **Conformance Suite** | `make conformance` | **12 / 12 PASS** (206 / 206 retired instructions match golden model) | `scripts/run_conformance.py` vs `tools/dsd8sim.py` |
| **Measured CPI (all 12 programs)** | VCD cycle count (`rst_n=1` to `halted=1`) | **1.112** overall (229 cycles / 206 retired); **1.000–1.023** on non-stalled programs | Measured from Icarus VCDs (Section 14) |
| **Constrained-Random ALU Test** | `tb/tb_alu_example.v` | **PASS** (directed corners + 10,000 random pairs × 8 ops = 80,000+ checks) | `make test` |
| **Waveforms Generated** | `make waveform PROGRAM=...` | Real `.vcd` captures for `sample01_multiply` and `case09_io_wait`; debug CDC is covered by a self-checking regression | `build/waveforms/*.vcd`, `tb/tb_debug_breakpoint_cdc.v` |
| **FPGA Place-and-Route / Timing** | — | Not run; no board clock-frequency claim is made | Open item (Section 16) |

---

## Contents

1. [Team and delegation of tasks](#1-team-and-delegation-of-tasks) — members, module ownership, hand-offs, working agreement
2. [Project implementation Gantt chart](#2-project-implementation-gantt-chart)
3. [Tools and platforms used](#3-tools-and-platforms-used) — tool flow, alternatives, design trade-offs
4. [Introduction and the DSD-8 instruction set](#4-introduction-and-the-dsd-8-instruction-set) — formats, opcodes, flags, encodings
5. [System design requirements (R1–R25)](#5-system-design-requirements-r1r25)
6. [System architecture](#6-system-architecture) — hierarchy, sub-module port scopes, I/O port map
7. [Instruction execution, timing and real waveforms](#7-instruction-execution-timing-and-real-waveforms) — clock-level operation, worked trace, real VCD captures
8. [Our additional part: Lightweight JTAG Debug TAP](#8-our-additional-part-lightweight-jtag-debug-tap) — JTAG history, IEEE 1149.1 derivation, 16-state FSM, IR/DR, CDC, role in DSD-8
9. [Process of development](#9-process-of-development)
10. [Module-by-module implementation and integration](#10-module-by-module-implementation-and-integration)
11. [Reported bugs and how they were resolved](#11-reported-bugs-and-how-they-were-resolved)
12. [Testbench design strategy](#12-testbench-design-strategy)
13. [Performance on our testbenches & real outputs](#13-performance-on-our-testbenches--real-outputs)
14. [CPI, bottlenecks and possible design improvements](#14-cpi-bottlenecks-and-possible-design-improvements)
15. [Key takeaways, challenges and lessons learned](#15-key-takeaways-challenges-and-lessons-learned)
16. [Known limitations and open items](#16-known-limitations-and-open-items)
17. [References](#17-references)
18. [How to run everything & repository layout](#18-how-to-run-everything--repository-layout)

---

## 1. Team and delegation of tasks

### 1.1 Who we are

We are a three-member team in the Digital System Design course at **Sukkur IBA University**, supervised by **Dr. Asim Samejo**: **Sayed Ahmed Ali Shah**, **Jai Kumar**, and **Sagar Ali**.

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

### 1.2 Delegation of responsibilities

| Member | Frozen Core Modules Owned | Additional / System Work | Verification & Documentation |
|---|---|---|---|
| **Sayed Ahmed Ali Shah** (`133-23-0032`) | `alu.v`, `register_file.v`, `flags_reg.v`, `prog_counter.v`, `data_memory.v` | Datapath flag/arithmetic edge-case verification | `tb_alu_example.v`, `scripts/run_unit_tests.py`, 4 conformance programs (ALU, edges, shifts, memory) |
| **Jai Kumar** (`133-23-0027`) | `control_unit.v`, `instr_decoder.v`, `instr_memory.v`, `dsd8_cpu.v`, `io_bus.v`, `dsd8_top.v` | Board-level 7-segment display integration & I/O ready-wait FSM | `tb_dsd8.v`, `tb_io_stall.v`, `sim/peripherals.v`, 4 conformance programs (branches, jumps, I/O, flags), `Makefile` |
| **Sagar Ali** (`133-23-0008`) | `dsd8_cpu_impl.v` (debug integration) | Lightweight JTAG TAP (`dsd8_debug_tap.v`, `dsd8_debug_top.v`), CDC synchronizers, trace buffer | `tb_debug_tap.v`, `tb_debug_cpu.v`, `tools/dsd8asm.py`, `tools/dsd8sim.py`, `scripts/run_conformance.py`, `scripts/lint.sh`, CI & hooks |

### 1.3 Module hand-offs & working agreement

- **Datapath ↔ Control**: `instr_decoder` extracts `opcode`, `rd`, `rs1`, `rs2`, `imm8`, `addr9`, `cond`, `port`, and `io_dir` combinationally; `control_unit` consumes `opcode`, `flags`, and `io_ready` to steer `pc_en`, `pc_load`, `rf_we`, `mem_we`, `io_rd`, `io_wr`, `flags_we`, `wb_sel`, `halted`, and `retire`.
- **Core ↔ JTAG TAP**: `dsd8_cpu` preserves the frozen course interface by instantiating `dsd8_cpu_impl` with debug inputs tied to `0`, while `dsd8_debug_top` wires `dsd8_debug_tap` directly to `dsd8_cpu_impl`.
- **CI & Hooks**: `./scripts/install_hooks.sh` installs a pre-push hook running `make lint && make test`. Pull requests follow `CONTRIBUTING.md` and `.github/CODEOWNERS`.

---

## 2. Project implementation Gantt chart

![DSD-8 Implementation Gantt Chart](assets/dsd8_gantt_chart.png)

---

## 3. Tools and platforms used

![DSD-8 Toolchain & Verification Pipeline](assets/dsd8_tool_flow.png)

| Tool | Version / Role | Why Chosen |
|---|---|---|
| **Icarus Verilog** | `12.0` (`iverilog`, `vvp`) | Open-source, fast CLI compilation, identical locally and in CI |
| **Verilator** | `5.020` (`--lint-only -Wall`) | Strict static checks for width mismatches, latches, and duplicate modules |
| **Python 3** | Assembler, golden simulator, test runners, and VCD-generation orchestration | Matches supplied course toolchain; portable across Linux/WSL/Windows |
| **GTKWave** | `.vcd` + `.gtkw` interactive waveform inspection | Installed in the audit environment; GUI inspection requires a display |
| **GNU Make** | `make lint`, `make test`, `make conformance`, `make all`, `make waveform` | Single-command reproducibility |
| **Git + GitHub** | Version control, feature branches, PR reviews | Enforces clean module ownership and CI checks |

---

## 4. Introduction and the DSD-8 instruction set

DSD-8 is an 8-bit Harvard microprocessor with fixed 16-bit instructions, separate instruction and data memories, and a dedicated 256-port I/O space. Separating instruction ROM from data RAM lets instruction fetch occur without contending with `LD`/`ST`, and keeping I/O in its own port space lets peripherals and the JTAG debugger be added without changing the ISA.

### Instruction formats (16-bit)

| Format | Bits `[15:12]` | Bits `[11:9]` | Bits `[8:0]` | Instructions |
|---|---|---|---|---|
| **R3** | `opcode` | `rd` | `rs1[8:6]`, `rs2[5:3]`, `000` | `ADD`, `SUB`, `AND`, `OR`, `XOR` |
| **R2** | `opcode` | `rd` | `rs1[8:6]`, `000`, `000` | `SHL`, `SHR` |
| **R2CMP** | `opcode` | `000` | `rs1[8:6]`, `rs2[5:3]`, `000` | `CMP` |
| **I** | `opcode` | `rd` | `0`, `imm8[7:0]` | `LDI` |
| **M** | `opcode` | `rd` (dest for `LD`, data for `ST`) | `rs1[8:6]` (base addr), `000000` | `LD`, `ST` |
| **J / Bcc** | `opcode` | `000` (`JMP`) / `cond[2:0]` (`Bcc`) | `addr9[8:0]` | `JMP`, `BEQ/BNE/BCS/BCC/BMI/BPL/BVS/BVC` |
| **P** | `opcode` | `rd` | `io_dir[8]` (`0`=IN, `1`=OUT), `port[7:0]` | `IN`, `OUT` |

### Complete opcode & branch table

| Opcode | Mnemonic | Operation | Flags | | `cond[2:0]` | Branch | Condition |
| :---: | :--- | :--- | :---: | :---: | :---: | :--- | :--- |
| `0x0` | `NOP` | No operation (`PC <= PC + 1`) | — | | `000` | `BEQ` | `Z == 1` |
| `0x1` | `LDI` | `Rd <= imm8` | — | | `001` | `BNE` | `Z == 0` |
| `0x2` | `LD` | `Rd <= DMEM[Rs1]` | — | | `010` | `BCS` | `C == 1` (no borrow) |
| `0x3` | `ST` | `DMEM[Rs1] <= Rd` | — | | `011` | `BCC` | `C == 0` (borrow) |
| `0x4` | `ADD` | `Rd <= Rs1 + Rs2` | `Z N C V` | | `100` | `BMI` | `N == 1` |
| `0x5` | `SUB` | `Rd <= Rs1 - Rs2` | `Z N C V` | | `101` | `BPL` | `N == 0` |
| `0x6` | `AND` | `Rd <= Rs1 & Rs2` | `Z N C V` | | `110` | `BVS` | `V == 1` |
| `0x7` | `OR` | `Rd <= Rs1 \| Rs2` | `Z N C V` | | `111` | `BVC` | `V == 0` |
| `0x8` | `XOR` | `Rd <= Rs1 ^ Rs2` | `Z N C V` | | | | |
| `0x9` | `SHL` | `Rd <= {Rs1[6:0], 0}`, `C <= Rs1[7]` | `Z N C V` | | | | |
| `0xA` | `SHR` | `Rd <= {0, Rs1[7:1]}`, `C <= Rs1[0]` | `Z N C V` | | | | |
| `0xB` | `CMP` | `Rs1 - Rs2` (result discarded) | `Z N C V` | | | | |
| `0xC` | `JMP` | `PC <= addr9` | — | | | | |
| `0xD` | `Bcc` | If `cond`: `PC <= addr9` | — | | | | |
| `0xE` | `IN` / `OUT` | `IR[8]=0`: `Rd<=IO[port]`; `IR[8]=1`: `IO[port]<=Rd` | — | | | | |
| `0xF` | `HLT` | Halt execution (`halted <= 1`) | — | | | | |

---

## 5. System design requirements (R1–R25)

| Req | Requirement | Implementation in `dsd8-SSJ` | Status |
|---|---|---|---|
| R1–R2 | 8 general-purpose 8-bit registers; `R0` not hard-wired to 0 | `rtl/register_file.v` (`regs[0:7]`) | **Met** |
| R3 | Only the 8 ALU/CMP instructions update `Z N C V` | `flags_we` asserted only for `4'h4`–`4'hB` in `control_unit.v` | **Met** (`case11_flags_preserved`) |
| R4–R5 | 512×16 ROM (`$readmemh`), 256×8 RAM | `rtl/instr_memory.v`, `rtl/data_memory.v` | **Met** |
| R6, R16 | Reset clears registers, flags, PC, and data memory | `regs`, `flags`, `pc` clear on `!rst_n`; `data_memory` starts zero through its initialization loop | **Partial** (the frozen RAM interface has no warm-reset clear) |
| R7 | Synchronous active-low reset (`rst_n`) | `always @(posedge clk) if (!rst_n)` across all sequential modules | **Met** |
| R8–R9 | `HLT` freezes PC and architectural state | `control_unit.v` enters `STOPPED`, `pc_en = 0`, `halted = 1` | **Met** |
| R10–R11 | Reserved bits = 0; `IN`/`OUT` honour `io_ready` | `tools/dsd8asm.py`; `control_unit.v` `IO_WAIT` state | **Met** (`tb_io_stall`, `case09_io_wait`) |
| R12 | Required module & frozen port names | All 11 spec modules + `dsd8_cpu` wrapper match frozen ports | **Met** |
| R13, R22 | In-order retirement, 1 `retire` pulse per instruction | `retire = cu_retire && execution_enable` | **Met** (12/12 conformance) |
| R14 | Combinational register reads; same-cycle write returns old value | `assign rd1 = regs[ra1]; assign rd2 = regs[ra2];` | **Met** |
| R15 | 9-bit arithmetic for `ADD`/`SUB`; `C` = no borrow | `rtl/alu.v` (`extended_sum`) | **Met** |
| R17–R18 | Branch on `cond`+`flags`; `ST` data from `rd` | `ra2 = (opcode == 4'h3 \|\| opcode == 4'hE) ? rd : rs2` | **Met** |
| R19–R21 | `io_bus` port decode, unmapped reads `0x00`, never stalls forever | `rtl/io_bus.v` + `sim/peripherals.v` | **Met** (`case10_unmapped_io`) |
| R23–R25 | Zero unused trace fields; unit tests + 10,000-pair random ALU test | `tb_alu_example.v` (80,000+ checks), I/O/debug/TAP/CDC benches | **Met** for the local regression scope |

---

## 6. System architecture

```mermaid
flowchart TD
    TOP["dsd8_top / dsd8_debug_top<br/>(clk, rst_n, switches, buttons, leds, seg, an, halted)"]
    TOP --> IMEM["instr_memory (512×16 ROM)"]
    TOP --> WRAP["dsd8_cpu (frozen wrapper) / dsd8_cpu_impl"]
    TOP --> BUS["io_bus (0x00–0x1F local, 0x20–0xFF peripheral)"]
    TOP -.->|"JTAG pins (dsd8_debug_top)"| TAP["dsd8_debug_tap (TCK domain)"]

    WRAP --> PC["prog_counter"]
    WRAP --> DEC["instr_decoder"]
    WRAP --> RF["register_file"]
    WRAP --> ALU["alu"]
    WRAP --> FLG["flags_reg"]
    WRAP --> DMEM["data_memory"]
    WRAP --> CU["control_unit"]
    BUS -.->|"sim/peripherals.v"| PER["UART, TIMER, SLOW_ECHO"]
```

### I/O Port Map (`rtl/io_bus.v` & `sim/peripherals.v`)

| Port | Name | Dir | Behavior |
| :---: | :--- | :---: | :--- |
| `0x00` | `SWITCHES` | R | Returns `switches[7:0]`; 0 wait states |
| `0x01` | `BUTTONS` | R | Returns `{3'b000, buttons[4:0]}`; 0 wait states |
| `0x02` | `LEDS` | W | Drives `leds[7:0]` on `io_wr && io_ready` |
| `0x10` | `SEG_VALUE` | W | Low nibble decoded to 7-segment `seg[6:0]` |
| `0x11` | `SEG_ENABLE` | W | Active-low digit anodes `an = ~seg_enable[3:0]` |
| `0x20`–`0x22` | `UART_TX/RX/STATUS` | R/W | Simulation-only behavioral model; not connected by the board tops |
| `0x30`–`0x31` | `TIMER_COUNT/CTRL` | R/W | Simulation-only 8-bit timer; not connected by the board tops |
| `0x40` | `SLOW_ECHO` | R/W | Simulation-only echo model; holds `io_ready` low for **0–7 cycles** |
| Other | Unmapped | R/W | Reads return `0x00`, writes discarded, never stalls |

---

## 7. Instruction execution, timing and real waveforms

### Control Unit FSM

![DSD-8 Control Unit FSM](assets/dsd8_control_fsm.png)

### Real Simulation Waveform 1: `sample01_multiply` (Single-Cycle Execution)

Captured directly from Icarus Verilog (`build/waveforms/sample01_multiply.vcd`, 10 ns clock period):

![Real Simulation Waveform: sample01_multiply](assets/wave_sample01_real.png)

- **0–35 ns**: `rst_n` is low; `imem_addr = 000`, `retire = 0`.
- **35 ns onward**: `rst_n` rises; one instruction retires every 10 ns clock cycle:
  - `PC=000` (`120d`): `LDI R1, 13` (`retire_rf_we=1`, `addr=1`, `data=0d`)
  - `PC=001` (`1407`): `LDI R2, 7` (`addr=2`, `data=07`)
  - `PC=005` (`b0a8`): `CMP R2, R5` (`retire_rf_we=0`, `retire_flags=2` i.e. `C=1`)
  - `PC=006` (`d00a`): `BEQ 0x00A` (not taken)
  - `PC=007` (`46c8`): `ADD R3, R3, R1` (`addr=3`, `data=0d`, `flags=0`)
  - `PC=008` (`54a0`): `SUB R2, R2, R4` (`addr=2`, `data=06`, `flags=2`)
  - `PC=009` (`c004`): `JMP 0x004` (branches back to `004`)

### Real Simulation Waveform 2: `case09_io_wait` (Multi-Cycle `SLOW_ECHO` Stall)

Captured directly from Icarus Verilog (`build/waveforms/case09_io_wait.vcd`):

![Real Simulation Waveform: case09_io_wait](assets/wave_case09_io_wait_real.png)

- **`PC=001` (`e340` = `OUT 0x40, R1`)**: `io_wr` asserts high while `io_ready` drops low for 3 cycles; `imem_addr` holds `001` and `retire` stays `0` until `io_ready` returns high at 85 ns.
- **`PC=002` (`e440` = `IN R2, 0x40`)**: `io_rd` asserts high while `io_ready` stays low for 8 cycles; once `io_ready` goes high at 185 ns, `R2` latches `0xA6` and `retire` pulses.
- **`PC=003` (`8650` = `XOR R3, R1, R2`)** and **`PC=004` (`f000` = `HLT`)**: complete in 1 cycle each, asserting `halted = 1` at 215 ns.

### Conceptual Timing Overview (Single-Cycle, I/O Stall, JTAG Step)

![DSD-8 Timing Overview](assets/dsd8_waveforms.jpg)

---

## 8. Our additional part: JTAG-style educational debug TAP

### 8.1 History & Background of JTAG (IEEE 1149.1)

In the mid-1980s, rising pin counts, multi-layer PCBs, and surface-mount / BGA packages made physical "bed-of-nails" in-circuit probing impractical. In 1985, a consortium of semiconductor and systems companies formed the **Joint Test Action Group (JTAG)** to standardize a minimal-pin serial test interface, ratified in 1990 as **IEEE Std 1149.1 (*Standard Test Access Port and Boundary-Scan Architecture*)**.

What began as a 4-wire (`TCK`, `TMS`, `TDI`, `TDO`) boundary-scan protocol for PCB interconnect testing evolved into the industry-standard transport for **on-chip processor debugging** (used in ARM CoreSight, RISC-V Debug Specification, and FPGA vendor tools), because it allows a host debugger to halt, single-step, set breakpoints, and inspect internal registers without consuming architectural instruction opcodes or data-memory addresses.

In beginner terms, debugging is needed because a final wrong value does not
identify the first bad instruction. JTAG gives a host four wires to send a
command and receive a result. `TCK` clocks the scan interface, `TMS` chooses
its state, `TDI` carries serial input, and `TDO` carries serial output. The TAP
controller uses those bits to select an instruction register (IR) or data
register (DR), capture a value, shift it, and apply an updated command.

The implementation contains the standard 16-state TAP sequence:

| State group | States and purpose |
|---|---|
| Reset/idle | `TEST_LOGIC_RESET` restores `IDCODE` and inactive controls; `RUN_TEST_IDLE` waits between scans |
| Data path | `SELECT_DR_SCAN`, `CAPTURE_DR`, `SHIFT_DR`, `EXIT1_DR`, `PAUSE_DR`, `EXIT2_DR`, `UPDATE_DR` select, capture, shift, pause, and apply a DR |
| Instruction path | `SELECT_IR_SCAN`, `CAPTURE_IR`, `SHIFT_IR`, `EXIT1_IR`, `PAUSE_IR`, `EXIT2_IR`, `UPDATE_IR` select, capture, shift, pause, and apply an IR |

The full state-by-state beginner explanation is in
[`docs/built_in_debugger_novelty.md`](docs/built_in_debugger_novelty.md).

### 8.2 How Our Lightweight JTAG TAP Is Derived & Designed

Our implementation (`rtl/dsd8_debug_tap.v` + `rtl/dsd8_debug_top.v`) derives a **compact, core-debug subset** of IEEE 1149.1:

| IEEE 1149.1 Concept | DSD-8 Lightweight Design | Engineering Rationale |
|---|---|---|
| **4-Wire TAP Port** | `tck`, `tms`, `tdi`, `tdo` | Standard host probe interface with only 4 extra board pins |
| **16-State TAP FSM** | Full IEEE 1149.1 16-state machine (`0`–`15`) | Works with standard JTAG scan walks; `5× TMS=1` from any state resets to `TEST_LOGIC_RESET` |
| **Instruction Register** | 4-bit `ir_shift` / `current_ir` (LSB-first) | Compact 4-bit opcode space for 5 debug instructions (`0x1`–`0x5`) |
| **Data Register** | 32-bit `dr_shift` (LSB-first) | Fixed 32-bit frame for `IDCODE`, `CONTROL`, `STATUS`, `REG_READ`, `TRACE_READ` |
| **`BYPASS` Register** | 1-bit `tdi -> dr_shift[0] -> tdo` on unknown IR | Maintains IEEE 1149.1 single-bit bypass behavior for unrecognized IR codes |
| **Omitted Features** | No boundary-scan I/O cells, no `TRST*` pin | Saves pad-ring area; TAP resets synchronously via `rst_n` on `posedge tck` or via `5× TMS=1` |

![DSD-8 16-State JTAG TAP FSM](assets/dsd8_jtag_fsm.jpg)

### 8.3 TAP Instruction & Data Registers

| IR Code | Name | Access | 32-bit Data Register Layout (LSB-first) |
| :---: | :--- | :---: | :--- |
| `4'h1` | `IDCODE` | R | `0x4453_4438` (ASCII `"DSD8"`), default IR after reset |
| `4'h2` | `CONTROL` | R/W | `{14'h0000, trace_index[2:0], reg_addr[2:0], break_addr[8:0], break_enable, cmd[1:0]}` |
| `4'h3` | `STATUS` | R | `{2'b00, debug_halted, debug_flags[3:0], debug_pc[8:0], debug_ir[15:0]}` |
| `4'h4` | `REG_READ` | R | `{24'h000000, debug_reg_data[7:0]}` (register `R0`–`R7` chosen by `CONTROL[14:12]`) |
| `4'h5` | `TRACE_READ` | R | `{3'b000, retire_pc[8:0], retire_ir[15:0], retire_flags[3:0]}` (entry `0`–`7` chosen by `CONTROL[17:15]`) |
| Other | `BYPASS` | R/W | 1-bit pass-through (`dr_shift[0] <= tdi`) |

| `CONTROL[1:0]` | Command | TAP Action (`UPDATE_DR`) | CPU Action (`clk` domain) |
| :---: | :--- | :--- | :--- |
| `2'b00` | `NOP` | Updates selectors & breakpoint only | No change to run state |
| `2'b01` | `HALT` | `debug_halt_request <= 1` | Stops CPU (`debug_stopped <= 1`) after 2-flop sync |
| `2'b10` | `STEP` | `debug_step_request <= ~debug_step_request` | Executes exactly 1 instruction, sets `breakpoint_skip`, then re-halts |
| `2'b11` | `RUN` | `debug_run_request <= ~debug_run_request` | Clears `debug_stopped`, sets `breakpoint_skip`, runs until `HLT`/halt/breakpoint |

### 8.4 Role in the Project & `TCK ↔ clk` Clock-Domain Crossing

![DSD-8 JTAG Debug TAP & CDC](assets/dsd8_jtag_tap.jpg)

1. **Non-Intrusive System Bring-Up**: Allows halting, single-stepping, and inspecting `PC`, `IR`, `ZNCV` flags, `R0`–`R7`, and the last 8 retired instructions without modifying the instruction set or program ROM.
2. **CDC & Breakpoint Safety**:
   - Halt, step, and run are single-bit command signals synchronized with two
     CPU-clock flip-flops.
   - Breakpoint enable and address are one bundled payload. The TAP holds the
     payload stable while a request toggle crosses two CPU-clock synchronizer
     stages; the CPU captures both fields on one `clk` edge and returns an
     acknowledgement toggle through two `TCK` synchronizer stages.
   - The TAP rejects a second breakpoint payload until the first is
     acknowledged. The CPU compares only the captured destination bundle, not
     independently synchronized address bits.
   - Toggle-based `STEP` and `RUN` signaling ensures a second `RUN` after
     hitting a breakpoint always generates a clean edge in `clk`.
3. **Zero Cost When Disabled**: `dsd8_cpu.v` ties all debug inputs to `0` for `dsd8_top` and the conformance harness.

---

## 9. Process of development

1. **Module-by-module RTL & unit tests**: Built and verified datapath (`alu`, `register_file`, `flags_reg`, `prog_counter`, `data_memory`) and control/I/O (`instr_decoder`, `control_unit`, `io_bus`) independently.
2. **Core integration & golden trace bring-up**: Integrated into `dsd8_cpu_impl` / `dsd8_cpu` and brought up instruction classes incrementally (`NOP` → `LDI` → `JMP` → ALU/flags → `LD/ST` → `Bcc` → `IN/OUT`) against `tools/dsd8sim.py`.
3. **Lightweight JTAG TAP add-on**: Added `dsd8_debug_tap` and `dsd8_debug_top` with `tb_debug_tap` and `tb_debug_cpu`.
4. **CI, lint, and hardening**: Enforced Verilator `-Wall`, unit tests, and conformance checks via `Makefile` and pre-push hooks.

---

## 10. Module-by-module implementation and integration

| File | Owner | Role | Verified By |
|---|---|---|---|
| `rtl/prog_counter.v` | Sayed Ahmed | 9-bit PC (`0x000` reset, `+1` or `branch_addr` load) | Conformance + `dsd8_top` |
| `rtl/instr_memory.v` | Jai Kumar | 512×16 ROM, `$readmemh(IMAGE)` / `+IMAGE=` | Conformance |
| `rtl/instr_decoder.v` | Jai Kumar | Combinational field slicing | Conformance |
| `rtl/register_file.v` | Sayed Ahmed | 8×8 2R1W register file, sync reset | Conformance |
| `rtl/alu.v` | Sayed Ahmed | 8-bit ALU + 9-bit `ADD`/`SUB` carry & overflow | `tb_alu_example.v` |
| `rtl/flags_reg.v` | Sayed Ahmed | 4-bit `{Z, N, C, V}` architectural register | `case11_flags_preserved` |
| `rtl/data_memory.v` | Sayed Ahmed | 256×8 RAM, combinational read, sync write | `case06_memory_roundtrip`, `case07_zero_memory` |
| `rtl/control_unit.v` | Jai Kumar | 3-state FSM (`RUN`, `IO_WAIT`, `STOPPED`) | `tb_io_stall.v`, conformance |
| `rtl/io_bus.v` | Jai Kumar | Port decode (`0x00`–`0x1F` local, `0x20+` peripheral) | `case08`–`case10`, `tb_io_stall.v` |
| `rtl/dsd8_cpu_impl.v` | Sagar Ali | Core datapath/control + debug CDC, breakpoint, shadow RF, trace buffer | `tb_debug_cpu.v`, conformance |
| `rtl/dsd8_cpu.v` | Jai Kumar | Frozen conformance wrapper tying debug ports off | `tb_dsd8.v`, `tb_io_stall.v` |
| `rtl/dsd8_debug_tap.v` | Sagar Ali | 16-state JTAG TAP, 4-bit IR, 32-bit DR, 1-bit `BYPASS` | `tb_debug_tap.v` |
| `rtl/dsd8_top.v` / `dsd8_debug_top.v` | Jai / Sagar | Board-level tops with 7-segment decoder | `verilator --lint-only -Wall` |

---

## 11. Reported bugs and how they were resolved

| # | Location | Symptom | Root Cause | Resolution |
|---|---|---|---|---|
| 1 | `rtl/dsd8_cpu.v` & `rtl/dsd8_cpu_impl.v` | `make test` failed (`0/4 ERROR`) and `verilator --lint-only` failed (`MODDUP`) | `dsd8_cpu_impl` was defined in both files and had diverged | Removed duplicate `dsd8_cpu_impl` from `dsd8_cpu.v`; added `dsd8_cpu_impl.v` to `run_conformance.py` |
| 2 | `scripts/lint.sh`, `install_hooks.sh` | `make lint` exited `127` (`/usr/bin/env: 'bash\r'`) | Windows CRLF line endings | Converted shell scripts to LF (`lint: clean`) |
| 3 | `rtl/dsd8_debug_tap.v` & `dsd8_cpu_impl.v` | Second `RUN` command after hitting a breakpoint did not resume CPU | `debug_run_request` was level-`1` and rising-edge detected | Changed `RUN` to toggle (`~debug_run_request`) and edge-detect `!=` |
| 4 | `rtl/dsd8_cpu_impl.v`, `rtl/dsd8_debug_tap.v` | Multi-bit `debug_break_addr[8:0]` CDC could capture a torn address and enable | Independent per-bit synchronizers and a comparison heuristic do not establish an atomic bus transfer | Added a held bundled enable/address payload with request/acknowledgement toggles; destination captures both fields coherently and TAP rejects updates while pending |
| 5 | `rtl/dsd8_debug_tap.v` | Unknown IR codes shifted 32 zeros instead of standard 1-bit bypass | Missing `BYPASS` path in `SHIFT_DR` | Implemented 1-bit `dr_shift[0] <= tdi` for unknown IRs |
| 6 | `tb/tb_debug_cpu.v`, `tb/tb_io_stall.v` | Reset-release race (`rst_n = 1` on `posedge clk`) caused simulator-dependent retire counts | Zero-delay race on `posedge clk` | Moved `rst_n = 1'b1` to `@(negedge clk)` |

---

## 12. Testbench design strategy

| Layer | Testbench / Script | What It Verifies |
|---|---|---|
| **Static Lint** | `scripts/lint.sh` | `verilator --lint-only -Wall` on both `dsd8_top` and `dsd8_debug_top` |
| **ALU Random** | `tb/tb_alu_example.v` | Directed edge cases + 10,000 random operand pairs across all 8 ALU ops |
| **I/O Handshake** | `tb/tb_io_stall.v` | Verifies `io_rd`/`io_wr`/`io_port`/`io_wdata` stability and PC freeze while `io_ready == 0` |
| **JTAG TAP Unit** | `tb/tb_debug_tap.v` | Scans `IDCODE`, `CONTROL`, `STATUS`, `REG_READ`, `TRACE_READ`, external reset, and TMS-sequence reset defaults |
| **Debug CPU Unit** | `tb/tb_debug_cpu.v` | Verifies initial halt, single-step, breakpoint hit, trace entry, and step-over-breakpoint |
| **Breakpoint CDC** | `tb/tb_debug_breakpoint_cdc.v` | Uses unrelated clocks; checks multi-bit updates while running/ halted, disable/re-enable, reset during transfer, and coherent capture |
| **Runner policy** | `tests/test_run_unit_tests.py` | Mocks compilation/simulation outcomes, duplicate verdicts, empty suites, and missing simulators |
| **System Conformance** | `tb/tb_dsd8.v` + `scripts/run_conformance.py` | Compares all 12 `.asm` programs line-by-line against `tools/dsd8sim.py` |

---

## 13. Performance on our testbenches & real outputs

### Live `make all` Execution Output

```text
./scripts/lint.sh
Linting rtl/*.v with: verilator --lint-only -Wall
lint: clean
python3 scripts/run_unit_tests.py

TESTBENCH                      RESULT
--------------------------------------------------
tb_alu_example.v               PASS
tb_debug_breakpoint_cdc.v      PASS
tb_debug_cpu.v                 PASS
tb_debug_tap.v                 PASS
tb_io_stall.v                  PASS
--------------------------------------------------
Total: 5 | Passed: 5 | Failed: 0 | Errors: 0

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

### Real Retirement Trace Excerpts (`build/conformance/*.dut.trace`)

**`case09_io_wait.dut.trace`** (`SLOW_ECHO` write/read + `XOR` match):
```text
0001 000 12a6 1 1 a6 0 00 00 0000
0002 001 e340 0 0 00 0 00 00 0000
0003 002 e440 1 2 a6 0 00 00 0000
0004 003 8650 1 3 00 0 00 00 1000
0005 004 f000 0 0 00 0 00 00 1000
```

**`sample01_multiply.dut.trace`** (first 10 lines of `13 × 7`):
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

## 14. CPI, bottlenecks and possible design improvements

![Measured Conformance & CPI Chart](assets/cpi_conformance_chart.png)

| Program | Retired Instructions | Clock Cycles | Measured CPI | Notes |
|---|---:|---:|---:|---|
| `case03_arithmetic_edges` | 11 | 11 | `1.000` | Overflow, carry, zero flags |
| `case04_branch_conditions` | 28 | 28 | `1.000` | All 8 `Bcc` conditions |
| `case05_shifts_and_cmp` | 10 | 10 | `1.000` | `SHL`, `SHR`, `CMP` |
| `case06_memory_roundtrip` | 11 | 11 | `1.000` | `ST` and `LD` round-trip |
| `case07_zero_memory` | 5 | 5 | `1.000` | Reset-zeroed RAM check |
| `case08_io_and_registers` | 12 | 17 | `1.417` | `IN`/`OUT` I/O wait cycles |
| `case09_io_wait` | 5 | 18 | `3.600` | `SLOW_ECHO` multi-cycle stall |
| `case10_unmapped_io` | 6 | 8 | `1.333` | Unmapped port `0x00` read |
| `case11_flags_preserved` | 13 | 14 | `1.077` | Non-ALU flag preservation |
| `case12_jump_and_logic` | 10 | 10 | `1.000` | `JMP`, `AND`, `OR`, `XOR` |
| `sample01_multiply` | 51 | 52 | `1.020` | `13 × 7 = 91` |
| `sample02_popcount` | 44 | 45 | `1.023` | Popcount of `0xB7` |
| **Total (All 12)** | **206** | **229** | **1.112** | **1.000–1.023** without I/O stalls |

### Bottlenecks & Future Improvements

1. **Single-cycle critical path**: ROM read → decode → register read → ALU/DMEM → writeback all sit in one clock period; pipelining `IF`/`EX` would raise $F_{\max}$.
2. **Combinational memory reads**: `instr_memory` and `data_memory` use combinational reads, which synthesize to FPGA LUTRAM instead of Block RAM.
3. **Shadow register file area**: `dsd8_cpu_impl` keeps a 64-FF shadow copy `debug_registers`; muxing `register_file`'s read port when halted would save flip-flops.
4. **`control_unit` bus masking**: `control_unit.v` asserts `io_rd` and `io_wr` together in `IO_WAIT` and relies on `dsd8_cpu_impl` to mask with `io_dir`.

---

## 15. Key takeaways, challenges and lessons learned

1. **Never keep duplicate module definitions**: Having `dsd8_cpu_impl` in both `dsd8_cpu.v` and `dsd8_cpu_impl.v` broke `make test` and `make lint` and allowed the two copies to diverge silently.
2. **Multi-bit CDC requires a handshake**: A 2-flop synchronizer per bit is safe for single-bit flags, but a 9-bit `break_addr` must be held as bundled data and captured with a request/acknowledgement protocol.
3. **Edge vs. toggle signaling across clock domains**: Toggle-based `STEP` and `RUN` requests cleanly support repeated resume commands from a breakpoint without extra handshakes.
4. **Reset-release timing in testbenches matters**: Releasing `rst_n` on `@(negedge clk)` eliminates simulator-order races between Icarus Verilog and Verilator.

---

## 16. Known limitations and open items

- **FPGA synthesis / place-and-route**: Not run on target hardware (e.g., Vivado/Basys 3); no $F_{\max}$ claim is made.
- **Warm `rst_n` on `data_memory`**: `data_memory.v` has no `rst_n` port (frozen spec) and is initialized to zero only at startup; a warm reset does not re-clear it.
- **TAP `tck` during reset**: `dsd8_debug_tap` uses synchronous reset on `posedge tck` (to satisfy Verilator's `SYNCASYNCNET` check), so `tck` must toggle during reset or `TMS=1` must be held for 5 `tck` cycles.
- **Breakpoint transfer timing**: A CONTROL update carrying a new breakpoint is accepted only after the previous breakpoint request has been acknowledged; an early breakpoint payload is rejected by the TAP.
- **Live `STATUS` polling**: Reading `STATUS` via JTAG while the CPU is running can sample changing signals; halt the CPU before reading `STATUS`, `REG_READ`, or `TRACE_READ`.

---

## 17. References

1. IEEE Std 1149.1 — *Standard Test Access Port and Boundary-Scan Architecture*.
2. Course Specification — *DSD-8 8-bit Harvard Microprocessor*.
3. Icarus Verilog (`iverilog` / `vvp`) — <https://steveicarus.github.io/iverilog/>
4. Verilator — <https://www.verilator.org/>
5. GTKWave — <https://gtkwave.sourceforge.net/>
6. D. M. Harris & S. L. Harris, *Digital Design and Computer Architecture*.

---

## 18. How to run everything & repository layout

```bash
cd dsd8-SSJ
make lint                                   # Verilator --lint-only -Wall
make test                                   # 5/5 unit testbenches
make conformance                            # 12/12 conformance programs
make all                                    # lint + test + conformance
make waveform PROGRAM=sample01_multiply     # generate VCD in build/waveforms/
```

```text
dsd8-SSJ/
├── rtl/            # Synthesizable Verilog-2005 RTL (core, memories, io_bus, JTAG TAP)
├── sim/            # Behavioral peripherals (UART, TIMER, SLOW_ECHO)
├── tb/             # Unit testbenches (tb_*.v) + conformance harness (tb_dsd8.v)
├── tests/          # Conformance assembly programs (tests/conformance/*.asm)
├── tools/          # Two-pass assembler (dsd8asm.py) + golden simulator (dsd8sim.py)
├── scripts/        # lint.sh, run_unit_tests.py, run_conformance.py, install_hooks.sh
├── docs/           # Debugger design notes, architecture diagrams, audit report
├── assets/         # Architecture, JTAG, real VCD waveforms, CPI chart, team photos
└── Makefile        # Top-level lint, test, conformance, and waveform targets
```
