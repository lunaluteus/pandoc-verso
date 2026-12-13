#!/usr/bin/env bash
set -euo pipefail

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# 1. Layer 1 with --id-prefix=paper1:
diff -u expected.verso \
  <(pandoc --from=markdown --to=../../../filters/verso.lua --id-prefix=paper1: input.md 2>"$tmp/v.err")
grep -qF "unresolved intra-document reference '#sec-other'" "$tmp/v.err"
grep -qF "unresolved intra-document reference '#lem-other'" "$tmp/v.err"
[ "$(wc -l < "$tmp/v.err")" -eq 2 ]

# 2. Layer 2 with --id-prefix=paper1:
diff -u blueprint-expected.verso \
  <(pandoc --from=markdown --to=../../../filters/verso-blueprint.lua --id-prefix=paper1: input.md 2>"$tmp/bp.err")
grep -qF "unresolved intra-document reference '#sec-other'" "$tmp/bp.err"
grep -qF "unresolved intra-document reference '#lem-other'" "$tmp/bp.err"
[ "$(wc -l < "$tmp/bp.err")" -eq 2 ]

# 3. Default (no --id-prefix) emits unprefixed ids
pandoc --from=markdown --to=../../../filters/verso-blueprint.lua input.md >"$tmp/default.verso" 2>"$tmp/def.err"
grep -qF "unresolved intra-document reference '#sec-other'" "$tmp/def.err"
grep -qF "unresolved intra-document reference '#lem-other'" "$tmp/def.err"
[ "$(wc -l < "$tmp/def.err")" -eq 2 ]
grep -qF 'tag := "bibliography"' "$tmp/default.verso"
! grep -qF 'paper1:' "$tmp/default.verso"
