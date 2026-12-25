import PandocVerso.Markup

open Verso.Genre Verso.Genre.Manual PandocVerso

#doc (Manual) "Manual Bibliography" =>

See \[OAI, Theorem 3.4\], \[KL, Bjorner\], and \[see KL, Section 2\].[^1] Verbatim `\begin{thebibliography}{9}` stays literal.

:::div "thm:main" +theorem
*Theorem 1*.  _By \[Elias\], the $`\mathrm{KL}` polynomial is well-defined._
:::

:::div +proof
_Proof._ Follows from \[OAI, Theorem 3.4\] and Theorem {span (reference := "thm:main") («reference-type» := "ref")}[{ref "thm:main" (domain := pandocAnchor)}[1]]. ◻
:::

:::div +thebibliography
99 OpenAI, _Combinatorial invariance of $`\mathrm{KL}` polynomials_, 2026. D. Kazhdan and G. Lusztig, _Representations of Coxeter groups and Hecke algebras_, Invent. Math. 53 (1979), 165–184. A. Björner and F. Brenti, _Combinatorics of Coxeter Groups_, Springer, 2005. B. Elias and G. Williamson, _The Hodge theory of Soergel bimodules_, building on \[KL\], Ann. of Math. 180 (2014).
:::

[^1]: Compare \[Bjorner, Ch. 5\].
