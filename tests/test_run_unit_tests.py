#!/usr/bin/env python3
"""Regression tests for the unit-test runner's verdict policy.

These tests mock simulator outcomes at the runner boundary. They do not claim
that a mocked outcome is a hardware or RTL result; they verify that the Python
runner cannot convert an invalid outcome into a false PASS.
"""

import importlib.util
import pathlib
import unittest
from unittest import mock


REPO_ROOT = pathlib.Path(__file__).resolve().parents[1]
RUNNER_PATH = REPO_ROOT / "scripts" / "run_unit_tests.py"
SPEC = importlib.util.spec_from_file_location("run_unit_tests", RUNNER_PATH)
RUNNER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(RUNNER)


class RunnerPolicyTests(unittest.TestCase):
    def test_successful_compilation_and_simulation(self):
        self.assertEqual(RUNNER.classify_compilation(0, ""), ("PASS", None))
        self.assertEqual(
            RUNNER.classify_simulation(0, "some diagnostic\nTESTBENCH: PASS\n"),
            ("PASS", None),
        )

    def test_compilation_failure_is_error(self):
        status, detail = RUNNER.classify_compilation(1, "syntax error")
        self.assertEqual(status, "ERROR")
        self.assertIn("syntax error", detail)

    def test_nonzero_simulator_with_pass_is_error(self):
        status, detail = RUNNER.classify_simulation(1, "TESTBENCH: PASS\ncrash")
        self.assertEqual(status, "ERROR")
        self.assertIn("status 1", detail)

    def test_fail_message_is_failure(self):
        status, detail = RUNNER.classify_simulation(0, "TESTBENCH: FAIL (2 errors)\n")
        self.assertEqual(status, "FAIL")
        self.assertIn("FAIL", detail)

    def test_missing_verdict_is_error(self):
        status, detail = RUNNER.classify_simulation(0, "simulation completed\n")
        self.assertEqual(status, "ERROR")
        self.assertIn("no valid", detail)

    def test_duplicate_or_contradictory_verdicts_are_errors(self):
        for output in (
            "TESTBENCH: PASS\nTESTBENCH: PASS\n",
            "TESTBENCH: FAIL (1 errors)\nTESTBENCH: FAIL (2 errors)\n",
            "TESTBENCH: PASS\nTESTBENCH: FAIL (1 errors)\n",
        ):
            status, detail = RUNNER.classify_simulation(0, output)
            self.assertEqual(status, "ERROR")
            self.assertIn("exactly one", detail)

    def test_empty_suite_is_nonzero(self):
        with mock.patch.object(RUNNER, "TB_DIR", pathlib.Path("/tmp/no-such-dsd8-tb")), \
             mock.patch.object(RUNNER, "BUILD_DIR", pathlib.Path("/tmp/dsd8-runner-test")), \
             self.assertRaises(SystemExit) as raised:
            RUNNER.main()
        self.assertNotEqual(raised.exception.code, 0)

    def test_missing_simulator_is_nonzero(self):
        with mock.patch.object(RUNNER, "TB_DIR", pathlib.Path("/tmp")), \
             mock.patch.object(RUNNER, "BUILD_DIR", pathlib.Path("/tmp/dsd8-runner-test")), \
             mock.patch.object(RUNNER.shutil, "which", return_value=None), \
             mock.patch.object(pathlib.Path, "glob", return_value=[pathlib.Path("/tmp/tb_fake.v")]), \
             self.assertRaises(SystemExit) as raised:
            RUNNER.main()
        self.assertEqual(raised.exception.code, 3)


if __name__ == "__main__":
    unittest.main()
