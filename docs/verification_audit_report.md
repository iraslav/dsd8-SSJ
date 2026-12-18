# DSD-8 Verification and Technical Audit Report

Audit date: 2026-12-18  
Repository: `iraslav/dsd8-SSJ` working tree at `d4a8cba` (`main`, three commits
behind `origin/main`)

## 1. Scope and evidence policy

This audit treats the RTL, testbenches, scripts, and reproducible command
output as the primary evidence. Existing README claims were checked against
the implementation. No commit or push was performed.

The repository was already dirty before the audit with untracked
`assets/dsd8_architecture.png`, `assets/dsd8_system_architecture.png`, and
`build/` outputs. Those files were preserved. The audit added source changes,
tests, documentation updates, and generated verification outputs; existing
assets were not overwritten, and documentation was inspected before being
rewritten for consistency.

## 2. Defects discovered and root causes

| Area | Defect | Root cause | Correction |
|---|---|---|---|
| TAP reset | A TMS reset sequence changed only `state`; `current_ir`, scan registers, command outputs, selectors, and breakpoint outputs retained old values. | The sequential TAP logic handled external `rst_n` but had no reset action on entry to `TEST_LOGIC_RESET`. | TMS reset now restores `IDCODE`, IR/DR state, inactive commands, zero selectors, and disabled/zero breakpoint fields. External `rst_n` remains a separate reset sampled on `TCK`. |
| Breakpoint CDC | A 9-bit address and enable were synchronized independently and compared with a stability heuristic. | Independent per-bit synchronizers do not prove an atomic multi-bit transfer and can expose a torn address. | Added a held bundled enable/address payload, a request toggle synchronized into `clk`, coherent destination capture, and an acknowledgement toggle synchronized back to `TCK`. TAP rejects a new payload while pending. |
| Reset during CDC | A pending breakpoint request could theoretically be toggled away by a TAP reset before the CPU sampled it. | Reset was being represented by the same request-toggle mechanism. | Added a separate TAP-reset event toggle. The CPU clears the active breakpoint bundle and aligns pending-request bookkeeping on that event, with reset priority over a stale request. |
| Unit runner | A simulator PASS string could override a non-zero simulator status; empty suites returned success; missing/duplicate/contradictory markers were not classified strictly. | The old runner searched for PASS before checking the simulator status and had permissive suite/marker handling. | Runner now requires successful compile, simulator status zero, and exactly one valid PASS. FAIL, missing/duplicate/contradictory verdicts, compile errors, simulation errors, empty suites, and missing tools are reported distinctly and return non-zero. |
| Comments | `rtl/data_memory.v` still called the implemented initialization a stub and said it did not initialize memory. | Comment was left over from the template before the initialization loop was added. | Comment now states the startup initialization and the frozen-interface warm-reset limitation. |
| Documentation | Debugger text described a per-bit breakpoint synchronizer, did not teach all 16 TAP states in sequence, and blurred board I/O with simulation peripherals. | Documentation had not followed the actual integration and CDC implementation. | Rewrote the beginner debugger guide, corrected README/project diagrams, documented the handshake assumptions, and identified `sim/peripherals.v` as simulation-only. |

## 3. Implementation changes

- `rtl/dsd8_debug_tap.v`: full TMS-reset state/control restoration; breakpoint
  request/acknowledgement tracking; separate TAP-reset event toggle.
- `rtl/dsd8_cpu_impl.v`: coherent destination-side breakpoint bundle capture;
  request and TAP-reset synchronizers; reset-priority handling; CPU-domain
  acknowledgement.
- `rtl/dsd8_debug_top.v` and `rtl/dsd8_cpu.v`: connect the new CDC signals while
  preserving the frozen public `dsd8_cpu` interface.
- `scripts/run_unit_tests.py`: strict verdict parser, status classification,
  dependency diagnostics, non-empty-suite requirement, preserved error output,
  and passed/failed/error totals.
- `tb/tb_debug_tap.v`: external-reset, five-TMS-reset, default-instruction,
  default-control, and post-reset scan checks.
- `tb/tb_debug_cpu.v`: updated for the explicit breakpoint request/acknowledge
  interface.
- `tb/tb_debug_breakpoint_cdc.v`: new unrelated-clock regression covering
  multi-bit address changes, running/halted updates, disable/re-enable,
  outstanding-transfer reset, TAP-reset event priority, and recovery.
- `tests/test_run_unit_tests.py`: mocked runner-policy tests for successful and
  failed compilation/simulation, FAIL, missing/duplicate/contradictory verdicts,
  empty suites, and missing Icarus executables.
- `tb/tb_alu_example.v`, `tb/tb_io_stall.v`, `tb/tb_debug_cpu.v`,
  `tb/tb_debug_tap.v`: optional `+VCD=...` capture hooks.
- `README.md`, `tb/README.md`, `docs/built_in_debugger_novelty.md`, and
  `docs/dsd8_project_diagrams.md`: consistency and beginner-facing updates.

## 4. CDC design and assumptions

The TAP owns `debug_break_enable` and `debug_break_addr` and holds them
unchanged while `break_update_pending` is set. It toggles
`debug_break_update_toggle` only when the prior transfer has been acknowledged.
The CPU synchronizes that one-bit toggle through two `clk` flip-flops. After the
toggle is visible, the bundled enable/address has been stable for at least the
two synchronizer stages, so the CPU captures both fields on one `clk` edge and
returns `debug_break_ack_toggle`. The TAP synchronizes that acknowledgement
through two `TCK` flip-flops.

The breakpoint comparator uses only the captured CPU-domain bundle. It never
compares independently synchronized address bits. A TAP reset uses a separate
toggle so that it cannot cancel an outstanding request by making the request
toggle change twice before the CPU observes it. The CPU gives the TAP-reset
event priority, disables the active breakpoint, and aligns request bookkeeping.

The protocol assumes the TAP source does not change the bundled payload while
its request is pending. The implementation enforces this for normal CONTROL
updates by rejecting an early breakpoint payload. The reset event is the
exception and is handled explicitly in the CPU domain.

## 5. Commands executed and actual results

Tool versions detected:

| Tool | Version/result |
|---|---|
| Icarus Verilog | 12.0 stable |
| VVP | 12.0 stable runtime |
| Verilator | 5.020 (2024-01-01) |
| Python | 3.12.3 |
| GNU Make | 4.3 |
| GTKWave | Installed at `/usr/bin/gtkwave`; GUI could not initialize because this session has no display |

Commands and results:

| Command | Exit | Result | Evidence |
|---|---:|---|---|
| `make lint` | 0 | PASS | Verilator lint-only on `dsd8_top` and `dsd8_debug_top`; clean, no warnings |
| `python3 scripts/run_unit_tests.py` | 0 | PASS | 5 total, 5 passed, 0 failed, 0 errors |
| `python3 tests/test_run_unit_tests.py` | 0 | PASS | 8 Python runner-policy tests passed; mocked missing-tool and empty-suite cases returned non-zero as expected |
| `python3 scripts/run_conformance.py` | 0 | PASS | 12/12 local assembly/ golden-model/RTL trace comparisons passed |
| `make all` | 0 | PASS | Lint, 5/5 unit tests, and 12/12 conformance all passed in one command |
| `make waveform PROGRAM=sample01_multiply` | 0 | PASS | Generated `build/waveforms/sample01_multiply.vcd`; selected conformance test passed |
| `make waveform PROGRAM=case09_io_wait` | 0 | PASS | Generated `build/waveforms/case09_io_wait.vcd`; selected conformance test passed |

The local conformance set is 12 programs, not the separate official 40-program
course suite. No official external suite was present in the repository.

## 6. Waveform generation and inspection

The unit benches were run with `+VCD=...` after the final RTL changes. VCD
headers and scopes were inspected from the generated files to confirm the
expected DUT hierarchy and signal presence. The self-checking benches also
reported PASS. GTKWave 3.3.116 was then launched in an isolated X session,
the selected signals were loaded by Tcl, and each capture was rendered to
PostScript and visually reviewed as a converted image. This is an actual
GTKWave inspection, not only a text-level VCD check.

| VCD | Stimulus, clocks, and reset | Important signals | Observed result/conclusion |
|---|---|---|---|
| `build/waveforms/alu_directed.vcd` | ALU directed vectors and 10,000 pseudo-random operand pairs per ALU opcode; combinational DUT, no clock requirement | `a`, `b`, `op`, `result`, `flag_z/n/c/v`, `extended_sum` | ALU bench PASS; VCD contains DUT result/flag signals and independent reference-test activity. |
| `build/waveforms/sample01_multiply.vcd` | Conformance CPU, 10 ns `clk`, synchronous reset, multiply program | PC, instruction, retire, register writeback, memory write, flags, ALU signals | Conformance PASS; VCD contains CPU reset/execution, ALU, register writeback, and branch/retire signals. |
| `build/waveforms/case09_io_wait.vcd` | Conformance CPU, 10 ns `clk`, `SLOW_ECHO` ready stalls | `io_rd`, `io_wr`, port/data, `io_ready`, PC, retire, control state | Conformance PASS; VCD contains the I/O request/ready/stall and retirement signals. |
| `build/waveforms/io_stall.vcd` | Direct CPU I/O-stall bench, 10 ns `clk`, reset then forced `io_ready=0/1` | PC, I/O request fields, ready, retire, writeback | Bench PASS; request fields remain available in the VCD during the stall. |
| `build/waveforms/debug_cpu.vcd` | Direct CPU debug bench, 10 ns `clk`, synchronous reset, halt/step/run/breakpoint stimulus | debug halted/PC, retire, breakpoint hit, active breakpoint bundle, request/ack toggle, trace data | Bench PASS; VCD contains halt, single-step, breakpoint, trace, and CDC acknowledgement signals. |
| `build/waveforms/debug_tap_reset_scan.vcd` | TAP bench, 10 ns `TCK`, external reset followed by IR/DR scans and five-TMS reset | TAP state/next state, `current_ir`, `ir_shift`, `dr_shift`, TDO, command outputs, breakpoint toggle | Bench PASS; VCD contains all 16 state parameters and scan/reset signals. |
| `build/waveforms/debug_breakpoint_cdc.vcd` | CPU `clk` period 10 ns and unrelated `TCK` period 14 ns, different phase; synchronous reset and multiple transfers | request meta/sync/seen, active enable/address, reset event, ack, breakpoint hit, PC | Bench PASS; VCD contains the coherent active bundle, request/ack path, reset event, and breakpoint comparator. |

Visual observations from the GTKWave renders:

- `phase1_debug_tap.vcd`: `TCK`, `TMS`, `TDI`, and `TDO` activity is visible
  alongside IR/DR state, `current_ir`, command toggles, and breakpoint reset
  behavior. The scan sequence returns to `IDCODE` after the TMS reset.
- `phase1_breakpoint_cdc.vcd`: the source address changes from `0x155` to
  `0x00A`, the active CPU-domain address follows only after the synchronized
  request/ack path, and breakpoint-hit/halted transitions occur at the tested
  destinations.
- `phase1_debug_cpu.vcd`: halt, step, run, breakpoint-hit, retire pulses, and
  rolling trace-pointer changes are visible in the expected sequence.
- `phase2_alu.vcd`: operand/opcode changes, result activity, and Z/N/C/V flag
  activity are visible across the directed and randomized ALU run.
- `phase2_io_stall.vcd`: the PC and I/O request fields hold while `io_ready`
  is low; retirement resumes when ready returns high.
- `phase2_sample01_multiply.vcd`: reset release, clocking, instruction/retire
  activity, register writeback fields, and flags are visible for the
  conformance execution.

The generated files are retained under `build/waveforms/` for later GTKWave
inspection on a machine with a display.

## 7. Verification matrix

| Test | Result | Evidence |
|---|---|---|
| TAP reset | PASS | `tb/tb_debug_tap.v`; external reset and five-TMS reset checks; `debug_tap_reset_scan.vcd` |
| Breakpoint CDC | PASS | `tb/tb_debug_breakpoint_cdc.v`; unrelated clocks and reset-race checks; `debug_breakpoint_cdc.vcd` |
| Unit tests | PASS | `make all`: 5/5 benches |
| Conformance tests | PASS | `make all`: 12/12 local programs, exact trace comparisons |
| Verilator lint | PASS | `make all`: clean for both tops |
| Waveform generation | PASS | Five unit-bench VCDs plus two conformance VCDs generated |
| Visual waveform inspection | COMPLETE | GTKWave 3.3.116 loaded and rendered six selected VCD captures in an isolated X session; the resulting traces were visually reviewed |

## 8. Remaining limitations and unresolved issues

- `data_memory.v` has no reset port in the frozen interface. Its zero contents
  are guaranteed by the startup initialization loop, not by a warm `rst_n`
  assertion.
- TAP reset and external TAP initialization are sampled on `posedge tck`; TCK
  must toggle while `rst_n` is asserted for that domain to observe it.
- `STATUS`, register data, and trace data are live CPU-domain values. Halt the
  CPU before taking a coherent multi-value snapshot.
- `sim/peripherals.v` models UART, timer, and `SLOW_ECHO` for simulation only;
  no FPGA place-and-route, timing, electrical, or physical peripheral
  verification was performed.
- The local 12-program regression is not proof of the instructor's official
  40-program suite.
- GTKWave visual inspection remains to be performed in a graphical
  environment. The VCDs and their signal inventories are available.
