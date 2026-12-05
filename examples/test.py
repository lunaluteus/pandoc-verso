#!/usr/bin/env python3
"""Golden-file test runner for pandoc-verso.

Discovers example directories anywhere under examples/ containing an input file:
  - input.{md,tex,json}                  input document (format inferred from extension)
  - args.txt (optional)                  extra pandoc flags (plus --stdin to feed via stdin)
  - expected.{verso,lean,err}            Layer 1 (verso.lua) expectation
  - blueprint-expected.{verso,lean,err}  Layer 2 (verso-blueprint.lua) expectation

An example directory may supply Layer 1, Layer 2, or both side by side.
"""

import argparse
import difflib
import shlex
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EXAMPLES_ROOT = ROOT / "examples"
WRITERS = [
    ("verso", ROOT / "verso.lua", "expected."),
    ("blueprint", ROOT / "verso-blueprint.lua", "blueprint-expected."),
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


def discover_cases(root: Path):
    return [p.parent for p in sorted(root.rglob("input.*")) if p.suffix in INPUT_FORMATS]


def run_expectation(cmd, writer: Path, case_dir: Path, inp: Path, exp_file: Path, update: bool):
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

    if exp_file.suffix == ".err":
        expected_sub = exp_file.read_text(encoding="utf-8").strip()
        if proc.returncode == 0:
            return f"expected failure containing {expected_sub!r}, but succeeded"
        if expected_sub not in proc.stderr:
            return f"expected stderr containing {expected_sub!r}, got:\n{proc.stderr}"
        return None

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


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--update", action="store_true", help="Overwrite golden files with actual output")
    args = parser.parse_args()

    cmd = pandoc_cmd()
    failures = []
    total = 0

    for case_dir in discover_cases(EXAMPLES_ROOT):
        inp = find_single(case_dir, "input.*")
        rel = case_dir.relative_to(EXAMPLES_ROOT).as_posix()
        matched_any = False
        for label, writer, prefix in WRITERS:
            exp_file = find_single(case_dir, f"{prefix}*")
            if exp_file is None:
                continue
            matched_any = True
            total += 1
            err = run_expectation(cmd, writer, case_dir, inp, exp_file, args.update)
            tag = f"{rel} ({label})"
            if err:
                print(f"FAIL {tag}\n{err}", file=sys.stderr)
                failures.append((tag, err))
            else:
                print(f"PASS {tag}")
        if not matched_any:
            total += 1
            err = "missing expected.* or blueprint-expected.*"
            print(f"FAIL {rel}\n{err}", file=sys.stderr)
            failures.append((rel, err))

    if failures:
        print(f"\n{len(failures)}/{total} tests failed.", file=sys.stderr)
        sys.exit(1)
    print(f"All {total} tests passed.")


if __name__ == "__main__":
    main()
