#!/usr/bin/env bash
set -euo pipefail

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

for writer in ../../../filters/verso.lua ../../../filters/verso-blueprint.lua; do
  diff -u expected.verso \
    <(pandoc --from=latex --to="$writer" input.tex 2>"$tmp/err")
  # Duplicate math label triggers standard duplicate-anchor warning
  grep -qF "duplicate anchor id 'eq:one' dropped" "$tmp/err"
  [ "$(wc -l < "$tmp/err")" -eq 1 ]

  # Composes cleanly with --id-prefix
  pandoc --from=latex --to="$writer" --id-prefix=paper1: input.tex >"$tmp/pref.verso" 2>"$tmp/pref.err"
  grep -qF '{span "paper1:eq:one"}[$$' "$tmp/pref.verso"
  grep -qF '{ref "paper1:eq:one" (domain := pandocAnchor)}' "$tmp/pref.verso"
done
