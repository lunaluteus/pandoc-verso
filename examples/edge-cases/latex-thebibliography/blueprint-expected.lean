import VersoBlueprint
import PandocVerso.Markup

open Verso.Genre Verso.Genre.Manual Informal PandocVerso

#doc (Manual) "Manual Bibliography" =>

See \[{ref "ref-OAI" (domain := pandocAnchor)}[1], Theorem 3.4\], \[{ref "ref-KL" (domain := pandocAnchor)}[KL79], {ref "ref-Bjorner" (domain := pandocAnchor)}[B–B]\], and \[see {ref "ref-KL" (domain := pandocAnchor)}[KL79], Section 2\].[^1] Verbatim `\begin{thebibliography}{9}` stays literal.

:::theorem "thm:main"
*Theorem 1*.  _By \[{ref "ref-Elias" (domain := pandocAnchor)}[2]\], the $`\mathrm{KL}` polynomial is well-defined._
:::

:::proof "thm:main"
_Proof._ Follows from \[{ref "ref-OAI" (domain := pandocAnchor)}[1], Theorem 3.4\] and Theorem {span (reference := "thm:main") («reference-type» := "ref")}[{bpref "thm:main"}[1]]. ◻
:::

::::div "refs" +references +«csl-bib-body»
:::div "ref-OAI" +«csl-entry»
\[1\] OpenAI, _Combinatorial invariance of $`\mathrm{KL}` polynomials_, 2026.
:::

:::div "ref-KL" +«csl-entry»
\[KL79\] D. Kazhdan and G. Lusztig, _Representations of Coxeter groups and Hecke algebras_, Invent. Math. 53 (1979), 165–184.
:::

:::div "ref-Bjorner" +«csl-entry»
\[B–B\] A. Björner and F. Brenti, _Combinatorics of Coxeter Groups_, Springer, 2005.
:::

:::div "ref-Elias" +«csl-entry»
\[2\] B. Elias and G. Williamson, _The Hodge theory of Soergel bimodules_, building on \[{ref "ref-KL" (domain := pandocAnchor)}[KL79]\], Ann. of Math. 180 (2014).
:::
::::

[^1]: Compare \[{ref "ref-Bjorner" (domain := pandocAnchor)}[B–B], Ch. 5\].
