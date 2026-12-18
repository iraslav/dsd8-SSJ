# DSD-8 JTAG-style educational debugger

## Why a processor needs a debugger

When a program is wrong, looking only at its final output often does not show
where the first mistake occurred. A debugger lets a developer stop the CPU at
a selected program counter, execute one instruction at a time, inspect
registers and flags, and review recently retired instructions. These actions
are useful during bring-up and verification because they do not require adding
debug instructions to the DSD-8 ISA.

## What JTAG means here

JTAG originally described a standardized serial test interface for inspecting
connections on a circuit board. Processor and FPGA tools also use the same
four-wire style of interface to move control and status information into and
out of a chip.

This project implements a **JTAG-style educational debug TAP implementing
selected IEEE 1149.1 concepts**. It is not a complete IEEE 1149.1
boundary-scan device: there are no boundary-scan cells, chain discovery, or
external `TRST*` pin.

The four pins are:

| Pin | Meaning | DSD-8 use |
|---|---|---|
| `TCK` | Test clock | Clocks the TAP state machine and scan registers |
| `TMS` | Test-mode select | Chooses the next TAP state on each rising `TCK` edge |
| `TDI` | Test data in | Serial data shifted into the instruction or data register |
| `TDO` | Test data out | Serial data shifted out of the selected register |

The TAP is clocked by `TCK`; the CPU runs from `clk`. Halt, run, and step are
single-bit control signals synchronized into the CPU domain. The breakpoint
enable and 9-bit address use a bundled-data request/acknowledgement toggle:
the TAP holds both fields stable, the CPU captures them together after the
request toggle has passed through two synchronizer stages, and the CPU returns
the acknowledgement toggle. A new breakpoint update is rejected until the
previous one is acknowledged.

## The TAP controller

The TAP is a finite-state machine. `TMS` is sampled on every rising `TCK`
edge, and the sampled value selects the next state. The state names are
standard; the data actions below describe this implementation.

| # | State | Purpose |
|---:|---|---|
| 0 | `TEST_LOGIC_RESET` | Reset the TAP to `IDCODE` and clear debugger controls |
| 1 | `RUN_TEST_IDLE` | Wait between scan operations |
| 2 | `SELECT_DR_SCAN` | Choose a data-register scan path |
| 3 | `CAPTURE_DR` | Load the selected data register into the DR shift register |
| 4 | `SHIFT_DR` | Shift data through `TDI` and `TDO` |
| 5 | `EXIT1_DR` | Leave data shifting, either to update or pause |
| 6 | `PAUSE_DR` | Temporarily stop shifting data |
| 7 | `EXIT2_DR` | Leave a data pause, either back to shift or toward update |
| 8 | `UPDATE_DR` | Apply a shifted CONTROL word |
| 9 | `SELECT_IR_SCAN` | Choose the instruction-register scan path |
| 10 | `CAPTURE_IR` | Load the IR capture pattern (`0001`) |
| 11 | `SHIFT_IR` | Shift the 4-bit instruction through `TDI` and `TDO` |
| 12 | `EXIT1_IR` | Leave instruction shifting, either to update or pause |
| 13 | `PAUSE_IR` | Temporarily stop shifting the instruction |
| 14 | `EXIT2_IR` | Leave an instruction pause, either back to shift or toward update |
| 15 | `UPDATE_IR` | Make the shifted instruction the active instruction |

The usual path for an instruction scan is:

`RUN_TEST_IDLE -> SELECT_DR_SCAN -> SELECT_IR_SCAN -> CAPTURE_IR -> SHIFT_IR -> EXIT1_IR -> UPDATE_IR -> RUN_TEST_IDLE`.

The usual path for a data scan is:

`RUN_TEST_IDLE -> SELECT_DR_SCAN -> CAPTURE_DR -> SHIFT_DR -> EXIT1_DR -> UPDATE_DR -> RUN_TEST_IDLE`.

Holding `TMS=1` for at least five rising `TCK` edges reaches
`TEST_LOGIC_RESET`. On entry, this implementation restores the active
instruction to `IDCODE`, clears the IR/DR scan state, clears halt/run/step
outputs and breakpoint selectors, and requests the reset breakpoint bundle.
This is separate from `rst_n`: `rst_n` initializes the TAP when it is sampled
on a `TCK` edge, while the TMS sequence resets the TAP during normal operation.

## Instruction and data registers

The 4-bit instruction register and all 32-bit data frames shift least
significant bit first.

| IR | Name | Captured data |
|---:|---|---|
| `1` | `IDCODE` | `0x44534438` |
| `2` | `CONTROL` | Current selectors and breakpoint configuration |
| `3` | `STATUS` | Halted state, flags, PC, and current instruction |
| `4` | `REG_READ` | Zero-extended selected register |
| `5` | `TRACE_READ` | Selected entry from the eight-entry retire trace |
| Other | `BYPASS` | One-bit `TDI` to `TDO` path |

`CONTROL` is laid out as follows:

| Bits | Meaning |
|---|---|
| `[1:0]` | `00` keep current run control, `01` halt, `10` single-step, `11` run |
| `[2]` | Breakpoint enable |
| `[11:3]` | Absolute 9-bit breakpoint address |
| `[14:12]` | Register index for `REG_READ` |
| `[17:15]` | Trace index; zero is the newest entry |
| `[31:18]` | Reserved; write zero |

`STATUS` is `{2'b00, halted, flags[3:0], PC[8:0], IR[15:0]}`. A trace entry is
`{3'b000, PC[8:0], IR[15:0], flags[3:0]}`. Halt the CPU before reading a
changing multi-register snapshot if coherent state is required.

## A beginner's scan sequence

1. Clock `TMS=1` for at least five rising `TCK` edges, then clock `TMS=0` to
   reach `RUN_TEST_IDLE`.
2. Enter the instruction path, shift `4'h2` (CONTROL) least significant bit
   first, and update the instruction.
3. Enter the data path, shift a 32-bit CONTROL word least significant bit
   first, and update it. The command reaches the CPU after synchronization.
4. Select `STATUS`, `REG_READ`, or `TRACE_READ`, capture its data register,
   and shift 32 bits out through `TDO`.
5. Use command `10` for one instruction or command `11` to resume execution.
6. Wait for the breakpoint acknowledgement before sending another breakpoint
   address/enable update. A CONTROL word received too early keeps the previous
   breakpoint fields, although its local register/trace selectors are updated.

## Hardware and simulation boundaries

`rtl/dsd8_top.v` and `rtl/dsd8_debug_top.v` expose actual board-facing
switches, buttons, LEDs, and seven-segment outputs. `dsd8_debug_top` also
exposes the four TAP pins. The UART, timer, and `SLOW_ECHO` behavior in
`sim/peripherals.v` is a simulation-only reference model used by the
conformance harness; it is not connected to physical board pins by either
board top. No external peripheral interface should be described as a
implemented FPGA peripheral without a separate hardware integration.

The normal `dsd8_top` keeps the frozen `dsd8_cpu` interface. The debug top uses
`dsd8_cpu_impl` and connects the TAP. Data memory has a frozen interface with
no reset input, so its zero contents come from the Verilog initialization loop
at startup; a warm `rst_n` assertion does not re-clear all 256 bytes.

## Limitations

- This is a selected, educational JTAG-style debug subset, not complete
  IEEE 1149.1 boundary-scan compliance.
- The TAP reset is sampled on `TCK`; `TCK` must toggle while `rst_n` is low if
  external reset initialization is required.
- Status, register, and trace values are live CPU-domain signals. Halt before
  taking a coherent snapshot.
- Local simulation and lint do not establish FPGA place-and-route timing,
  electrical behavior, or full official course-suite compliance.
