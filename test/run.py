#!/usr/bin/env python3
"""Golden-file test runner for pandoc-verso.

Discovers testcase directories under:
  - test/verso/     (tested with verso.lua)
  - test/blueprint/ (tested with verso-blueprint.lua)

Each testcase directory contains:
  - input.{json,md,tex}             input document
  - args.txt (optional)             extra pandoc flags (plus --stdin to feed via stdin)
  - expected.{verso,lean}           exact expected stdout
    OR expected.err                 expected substring in stderr (non-zero exit)
"""

import argparse
import difflib
import shlex
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TEST_ROOT = ROOT / "test"
SUITES = [
    ("verso", ROOT / "verso.lua"),
    ("blueprint", ROOT / "verso-blueprint.lua"),
]
INPUT_FORMATS = {
    ".json": "json",
    ".md": "markdown",
    ".tex": "latex",
}


def pandoc_cmd():
    if shutil.which("pandoc"):
        return ["pandoc"]
    if shutil.which("quarto"):
        return ["quarto", "pandoc"]
    raise RuntimeError("Neither 'pandoc' nor 'quarto' found in PATH")


def find_single(directory: Path, pattern: str):
    matches = sorted(directory.glob(pattern))
    if len(matches) > 1:
        raise RuntimeError(f"{directory}: multiple matches for {pattern}: {matches}")
    return matches[0] if matches else None


def discover_cases(suite_dir: Path):
    cases = []
    for path in sorted(suite_dir.rglob("input.*")):
        if path.suffix in INPUT_FORMATS:
            cases.append(path.parent)
    return cases


def run_case(cmd, writer: Path, case_dir: Path, update: bool):
    inp = find_single(case_dir, "input.*")
    fmt = INPUT_FORMATS[inp.suffix]
    args_file = case_dir / "args.txt"
    extra = shlex.split(args_file.read_text(encoding="utf-8")) if args_file.exists() else []
    use_stdin = "--stdin" in extra
    pandoc_args = [a for a in extra if a != "--stdin"]

    full_cmd = [*cmd, f"--from={fmt}", f"--to={writer}", *pandoc_args]
    if use_stdin:
        proc = subprocess.run(
            full_cmd,
            cwd=case_dir,
            input=inp.read_text(encoding="utf-8"),
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
        )
    else:
        proc = subprocess.run(
            [*full_cmd, inp.name],
            cwd=case_dir,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
        )

    err_file = case_dir / "expected.err"
    if err_file.exists():
        expected_sub = err_file.read_text(encoding="utf-8").strip()
        if proc.returncode == 0:
            return f"expected failure containing {expected_sub!r}, but succeeded"
        if expected_sub not in proc.stderr:
            return f"expected stderr containing {expected_sub!r}, got:\n{proc.stderr}"
        return None

    exp_file = find_single(case_dir, "expected.*")
    if exp_file is None:
        return "missing expected.{verso,lean,err}"
    if proc.returncode != 0:
        return f"pandoc exited {proc.returncode}:\n{proc.stderr}"

    if update:
        exp_file.write_text(proc.stdout, encoding="utf-8")
        return None

    expected = exp_file.read_text(encoding="utf-8")
    if proc.stdout != expected:
        diff = "".join(
            difflib.unified_diff(
                expected.splitlines(keepends=True),
                proc.stdout.splitlines(keepends=True),
                fromfile=str(exp_file.relative_to(ROOT)),
                tofile="actual",
            )
        )
        return f"output mismatch:\n{diff}"
    return None


def check_examples(cmd, update: bool):
    examples_dir = ROOT / "examples"
    pairs = [
        ("latex", ROOT / "verso-blueprint.lua", "arithmetic.tex", "Arithmetic.lean"),
        ("markdown", ROOT / "verso.lua", "notes.md", "Notes.lean"),
    ]
    failures = []
    for fmt, writer, src, dst in pairs:
        proc = subprocess.run(
            [*cmd, f"--from={fmt}", f"--to={writer}", "--standalone", src],
            cwd=examples_dir,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            check=True,
        )
        target = examples_dir / dst
        if update:
            target.write_text(proc.stdout, encoding="utf-8")
        elif proc.stdout != target.read_text(encoding="utf-8"):
            failures.append((f"examples/{dst}", "generated output differs from committed example"))
        else:
            print(f"PASS examples/{dst}")
    return failures


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--update", action="store_true", help="Overwrite golden files with actual output")
    args = parser.parse_args()

    cmd = pandoc_cmd()
    failures = []
    total = 0

    for suite_name, writer in SUITES:
        for case_dir in discover_cases(TEST_ROOT / suite_name):
            rel = case_dir.relative_to(TEST_ROOT).as_posix()
            total += 1
            err = run_case(cmd, writer, case_dir, args.update)
            if err:
                print(f"FAIL {rel}\n{err}", file=sys.stderr)
                failures.append((rel, err))
            else:
                print(f"PASS {rel}")

    example_failures = check_examples(cmd, args.update)
    total += 2
    for name, err in example_failures:
        print(f"FAIL {name}: {err}", file=sys.stderr)
        failures.append((name, err))

    if failures:
        print(f"\n{len(failures)}/{total} tests failed.", file=sys.stderr)
        sys.exit(1)
    print(f"All {total} tests passed.")


if __name__ == "__main__":
    main()
