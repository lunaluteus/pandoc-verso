#!/usr/bin/env bash
set -euo pipefail

# 1. Direct reader -> verso / verso-blueprint (zero warnings)
err=$(mktemp)
trap 'rm -f "$err"' EXIT

diff -u expected.lean <(pandoc --from=../../../filters/latex-thebibliography.lua --standalone --to=../../../filters/verso.lua input.tex 2>"$err")
[ ! -s "$err" ] || { echo "unexpected warning on verso.lua:" >&2; cat "$err" >&2; exit 1; }

diff -u blueprint-expected.lean <(pandoc --from=../../../filters/latex-thebibliography.lua --standalone --to=../../../filters/verso-blueprint.lua input.tex 2>"$err")
[ ! -s "$err" ] || { echo "unexpected warning on verso-blueprint.lua:" >&2; cat "$err" >&2; exit 1; }

# 2. Two-step JSON pipeline matches direct pipeline byte-for-byte
diff -u blueprint-expected.lean <(
  pandoc --from=../../../filters/latex-thebibliography.lua --to=json input.tex \
    | pandoc --from=json --standalone --to=../../../filters/verso-blueprint.lua
)

# 3. --id-prefix prefixes both `ref-*` anchors and citation links
prefixed=$(
  pandoc --from=../../../filters/latex-thebibliography.lua --to=json input.tex \
    | pandoc --from=json --id-prefix=p1: --to=../../../filters/verso-blueprint.lua
)
grep -q ':::div "p1:ref-OAI"' <<<"$prefixed"
grep -q '{ref "p1:ref-OAI" (domain := pandocAnchor)}\[1\]' <<<"$prefixed"

# 4. Plain built-in LaTeX reader fallback degrades unresolved Cite cleanly (not raw inline code)
diff -u fallback-expected.lean <(
  pandoc --from=latex --to=json input.tex \
    | pandoc --from=json --standalone --to=../../../filters/verso.lua 2>"$err"
)
grep -q 'degraded: unresolved Cite' "$err"

# 5. Unresolved citation key and duplicate \bibitem key emit warnings without failing
warn_tex='
\documentclass{article}
\begin{document}
See \cite{A,Missing}.
\begin{thebibliography}{9}
\bibitem{A} First.
\bibitem{A} Duplicate.
\end{thebibliography}
\end{document}
'
out=$(pandoc --from=../../../filters/latex-thebibliography.lua --to=../../../filters/verso.lua <<<"$warn_tex" 2>"$err")
grep -q "duplicate \\\\bibitem key 'A'" "$err"
grep -q "unresolved citation key 'Missing'" "$err"
grep -q '{ref "ref-A" (domain := pandocAnchor)}\[1\], Missing' <<<"$out"
