import PandocVerso.Markup

open Verso.Genre Verso.Genre.Manual PandocVerso

#doc (Manual) "Arithmetic Notes" =>

# Addition
%%%
tag := "sec:addition"
%%%

:::div "def:zero" +definition
*Definition 1*.  _Zero is the smallest natural number._
:::

:::div "lem:zero" +lemma
*Lemma 2* (Right identity).  _For every $`n \in \mathbb{N}`, $`n + 0 = n`._
:::

:::div "thm:succ" +theorem
*Theorem 3* (Successor law).  _By Lemma {span (reference := "lem:zero") («reference-type» := "ref")}[{ref "lem:zero" (domain := pandocAnchor)}[2]] and Section {span (reference := "sec:addition") («reference-type» := "ref")}[{ref "sec:addition"}[1]], every $`n \in \mathbb{N}` satisfies $`n + 1 = \operatorname{succ}(n)`._
:::

:::div +proof
_Proof._ This follows immediately from the recursive definition of addition. ◻
:::

:::div "rem:order" +remark
_Remark 1_.  Notice how the proof above is automatically bound to Theorem {span (reference := "thm:succ") («reference-type» := "ref")}[{ref "thm:succ" (domain := pandocAnchor)}[3]].[^1]
:::

[^1]: Nested proofs inside a theorem environment are also supported.
