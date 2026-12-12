#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

for writer in verso verso-blueprint; do
  pandoc -f html -t "../../../filters/$writer.lua" input.html >"$tmp/out" 2>"$tmp/err"
  diff -u expected.verso "$tmp/out"
  grep -qF 'Verso does not support merged cells' "$tmp/err"
  [ "$(wc -l < "$tmp/err")" -eq 1 ]
done

check_error() {
  if pandoc -f html -t ../../../filters/verso-blueprint.lua > /dev/null 2>"$tmp/err" <<< "$1"; then
    exit 1
  fi
  grep -qF "$2" "$tmp/err"
}
check_error '<table><tr><td colspan="2"><span id="x">A</span></td></tr></table>' 'cannot duplicate an anchor'
check_error '<table><tr><td colspan="2"><div id="thm-x">A</div></td></tr></table>' 'cannot duplicate an anchor'
check_error '<div id="thm-x">A</div><table><tr><td colspan="2"><div class="proof" data-of="thm-x">B</div></td></tr></table>' 'cannot duplicate a Blueprint proof'
