#!/usr/bin/env bash
set -euo pipefail

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# 1. Markdown golden checks for both Layer 1 and Layer 2
diff -u expected.verso \
  <(pandoc --from=markdown --to=../../../filters/verso.lua input.md 2>"$tmp/v.err")
grep -qF "unresolved intra-document reference '#sec-external'" "$tmp/v.err"
grep -qF "unresolved intra-document reference '#lem-external'" "$tmp/v.err"
grep -qF "Verso lacks native equivalents; degraded: nested Header (1)" "$tmp/v.err"
[ "$(wc -l < "$tmp/v.err")" -eq 3 ]

diff -u blueprint-expected.verso \
  <(pandoc --from=markdown --to=../../../filters/verso-blueprint.lua input.md 2>"$tmp/bp.err")
grep -qF "unresolved intra-document reference '#sec-external'" "$tmp/bp.err"
grep -qF "unresolved intra-document reference '#lem-external'" "$tmp/bp.err"
grep -qF "Verso lacks native equivalents; degraded: nested Header (1)" "$tmp/bp.err"
[ "$(wc -l < "$tmp/bp.err")" -eq 3 ]

# 2. LaTeX forward references to unprefixed theorem and unprefixed section
pandoc --from=latex --to=../../../filters/verso-blueprint.lua input.tex \
  >"$tmp/tex.verso" 2>"$tmp/tex.err"
[ ! -s "$tmp/tex.err" ]
grep -qF '{bpref "main"}' "$tmp/tex.verso"
grep -qF '{ref "background"}' "$tmp/tex.verso"
! grep -qF '{ref "background" (domain := pandocAnchor)}' "$tmp/tex.verso"
