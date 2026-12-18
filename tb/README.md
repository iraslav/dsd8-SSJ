# tb/ -- testbenches

## `tb_dsd8.v` -- the conformance harness

This is "the supplied harness" from Section 8.3 of the spec. It is run
by `scripts/run_conformance.py`, not by hand, and you do not modify it
-- everyone is graded against the same file. See the comments at the
top of `tb_dsd8.v` for exactly what it wires up.

## Your own unit testbenches (Section 8.5, R24)

The ALU and debug TAP have self-checking testbenches. `tb_alu_example.v`
also serves as an example of the pattern:

1. Instantiate the DUT.
2. Compute the expected result **independently** -- do not copy the
   DUT's own logic into the testbench, or a bug you make once will
   agree with itself twice.
3. Apply directed vectors; the ALU test additionally checks 10,000
   deterministic pseudo-random pairs for every ALU opcode and the R25
   corner-case operands.
4. Count mismatches and print exactly one final line:
   `TESTBENCH: PASS` or `TESTBENCH: FAIL (N errors)`.

`scripts/run_unit_tests.py` requires compilation success, simulator exit status
zero, and exactly one valid verdict. Duplicate or contradictory verdicts,
missing verdicts, and non-zero simulator exits are errors. Keep the convention
in every testbench you add, and name files `tb_<module>.v` so the script finds
them automatically.

`tb_debug_tap.v` checks IDCODE, debug control updates, captured status,
register, and trace data through the TAP scan path, plus external reset and
the five-TMS TAP reset sequence.
`tb_debug_cpu.v` checks synchronized halt, single-step, breakpoint, and
trace behavior at the CPU boundary.
`tb_debug_breakpoint_cdc.v` drives unrelated TCK and CPU clocks and checks
coherent multi-bit breakpoint updates while running and halted, disable and
re-enable, and reset during an outstanding transfer.
`tb_io_stall.v` checks stable I/O requests and verifies that the PC,
register writeback, and retire trace wait for `io_ready`.

`tests/test_run_unit_tests.py` exercises the runner's mocked compile/simulation
classification policy, including empty suites and missing simulator tools.
