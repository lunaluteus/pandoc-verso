#!/usr/bin/env bash
set -euo pipefail

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# 1. Layer 1 with --id-prefix=paper1:
diff -u expected.verso \
  <(pandoc --from=markdown --to=../../../filters/verso.lua --id-prefix=paper1: input.md 2>"$tmp/v.err")
[ ! -s "$tmp/v.err" ]

# 2. Layer 2 with --id-prefix=paper1: (blueprint statements stay global)
diff -u blueprint-expected.verso \
  <(pandoc --from=markdown --to=../../../filters/verso-blueprint.lua --id-prefix=paper1: input.md 2>"$tmp/bp.err")
[ ! -s "$tmp/bp.err" ]

# 3. Default (no --id-prefix) emits unprefixed ids
pandoc --from=markdown --to=../../../filters/verso-blueprint.lua input.md >"$tmp/default.verso" 2>"$tmp/def.err"
[ ! -s "$tmp/def.err" ]
grep -qF 'tag := "bibliography"' "$tmp/default.verso"
! grep -qF 'paper1:' "$tmp/default.verso"
