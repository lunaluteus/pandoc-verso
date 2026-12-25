#!/usr/bin/env bash
set -euo pipefail

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

diff -u expected.verso \
  <(pandoc --from=markdown --to=../../../filters/verso.lua input.md 2>"$tmp/v.err")
[ ! -s "$tmp/v.err" ]

# Also verify `--id-prefix` produces distinct ASCII-safe tags and files without warnings
pandoc --from=markdown --to=../../../filters/verso.lua --id-prefix=ch1: input.md >"$tmp/p.verso" 2>"$tmp/p.err"
[ ! -s "$tmp/p.err" ]
grep -qF 'tag := "ch1-u-' "$tmp/p.verso"
grep -qF 'file := "ch1-u-' "$tmp/p.verso"
! grep -qF 'tag := "引言"' "$tmp/p.verso"
