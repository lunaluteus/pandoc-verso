#!/usr/bin/env bash
set -euo pipefail

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# 1. Markdown golden checks for both Layer 1 and Layer 2
diff -u expected.verso \
  <(pandoc --from=markdown --to=../../../filters/verso.lua input.md 2>"$tmp/v.err")
[ ! -s "$tmp/v.err" ]

diff -u blueprint-expected.verso \
  <(pandoc --from=markdown --to=../../../filters/verso-blueprint.lua input.md 2>"$tmp/bp.err")
[ ! -s "$tmp/bp.err" ]

# 2. LaTeX forward references to unprefixed theorem and unprefixed section
pandoc --from=latex --to=../../../filters/verso-blueprint.lua input.tex \
  >"$tmp/tex.verso" 2>"$tmp/tex.err"
[ ! -s "$tmp/tex.err" ]
grep -qF '{bpref "main"}' "$tmp/tex.verso"
grep -qF '{ref "background"}' "$tmp/tex.verso"
! grep -qF '{ref "background" (domain := pandocAnchor)}' "$tmp/tex.verso"
