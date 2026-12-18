#!/usr/bin/env python3
"""Compile and run every self-checking unit testbench under ``tb/``.

The testbench protocol is deliberately strict. A PASS requires successful
compilation, a zero simulator exit status, and exactly one standalone
``TESTBENCH: PASS`` line. A single standalone FAIL line is a test failure;
missing, duplicated, or contradictory verdicts are runner errors.
"""

import pathlib
import re
import shutil
import subprocess
import sys

REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent
RTL = REPO_ROOT / "rtl"
TB_DIR = REPO_ROOT / "tb"
BUILD_DIR = REPO_ROOT / "build" / "unit"

PASS_RE = re.compile(r"^\s*TESTBENCH:\s+PASS\s*$")
FAIL_RE = re.compile(r"^\s*TESTBENCH:\s+FAIL(?:\s+.*)?$")


def run(cmd):
    """Run a command and turn a missing executable into a useful error."""
    try:
        return subprocess.run(cmd, capture_output=True, text=True)
    except FileNotFoundError as exc:
        raise RuntimeError(
            f"'{cmd[0]}' is not installed or not on PATH ({exc}). "
            "Install Icarus Verilog (iverilog and vvp) before running unit tests."
        ) from exc


def _output(result):
    return (result.stdout or "") + (result.stderr or "")


def classify_compilation(returncode, output):
    """Return the runner status for a mocked/real compiler invocation."""
    if returncode == 0:
        return "PASS", None
    return "ERROR", "compilation failed\n" + (output or "<no compiler output>")


def classify_simulation(returncode, output):
    """Return ``(status, detail)`` for one simulator result."""
    pass_lines = [line for line in output.splitlines() if PASS_RE.fullmatch(line)]
    fail_lines = [line for line in output.splitlines() if FAIL_RE.fullmatch(line)]
    verdict_count = len(pass_lines) + len(fail_lines)

    if returncode != 0:
        return "ERROR", (
            f"simulator exited with status {returncode}; a non-zero exit is "
            "never a passing test\n" + (output or "<no simulator output>")
        )
    if len(pass_lines) == 1 and not fail_lines:
        return "PASS", None
    if len(fail_lines) == 1 and not pass_lines:
        return "FAIL", fail_lines[0] + ("\n" + output if output else "")
    if verdict_count == 0:
        return "ERROR", (
            "no valid TESTBENCH: PASS/FAIL verdict was found\n" +
            (output or "<no simulator output>")
        )
    return "ERROR", (
        f"expected exactly one unambiguous verdict, found {verdict_count} "
        f"({len(pass_lines)} PASS, {len(fail_lines)} FAIL)\n{output}"
    )


def format_detail(detail):
    for line in detail.rstrip().splitlines():
        print(f"    {line}")


def main():
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    tb_files = sorted(p for p in TB_DIR.glob("tb_*.v") if p.name != "tb_dsd8.v")

    if not tb_files:
        print(
            f"error: no unit testbenches found under {TB_DIR} "
            "(expected tb_<module>.v files)",
            file=sys.stderr,
        )
        sys.exit(2)

    missing = [tool for tool in ("iverilog", "vvp") if shutil.which(tool) is None]
    if missing:
        print(
            "error: required simulator executable(s) not found: " +
            ", ".join(missing),
            file=sys.stderr,
        )
        print(
            "Install Icarus Verilog 12 or later and ensure both iverilog and "
            "vvp are on PATH.",
            file=sys.stderr,
        )
        sys.exit(3)

    rtl_sources = [str(p) for p in sorted(RTL.glob("*.v"))]
    results = []
    for tb_path in tb_files:
        sim_bin = BUILD_DIR / (tb_path.stem + ".vvp")
        compile_cmd = [
            "iverilog", "-g2005", "-s", tb_path.stem, "-o", str(sim_bin)
        ] + rtl_sources + [str(tb_path)]
        try:
            compile_result = run(compile_cmd)
        except RuntimeError as exc:
            results.append((tb_path.name, "ERROR", str(exc)))
            continue

        compile_output = _output(compile_result)
        compile_status, compile_detail = classify_compilation(
            compile_result.returncode, compile_output
        )
        if compile_status != "PASS":
            results.append((tb_path.name, compile_status, compile_detail))
            continue

        try:
            sim_result = run(["vvp", str(sim_bin)])
        except RuntimeError as exc:
            results.append((tb_path.name, "ERROR", str(exc)))
            continue

        status, detail = classify_simulation(sim_result.returncode, _output(sim_result))
        results.append((tb_path.name, status, detail))

    print()
    print(f"{'TESTBENCH':30s} RESULT")
    print("-" * 50)
    for name, status, detail in results:
        print(f"{name:30s} {status}")
        if detail:
            format_detail(detail)
    print("-" * 50)
    n_pass = sum(status == "PASS" for _, status, _ in results)
    n_fail = sum(status == "FAIL" for _, status, _ in results)
    n_error = sum(status == "ERROR" for _, status, _ in results)
    print(
        f"Total: {len(results)} | Passed: {n_pass} | "
        f"Failed: {n_fail} | Errors: {n_error}"
    )
    print()

    sys.exit(0 if results and n_fail == 0 and n_error == 0 else 1)


if __name__ == "__main__":
    main()
