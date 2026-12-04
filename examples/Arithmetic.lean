import VersoBlueprint
import PandocVerso.Markup

open Verso.Genre Verso.Genre.Manual Informal PandocVerso

set_option pandocVerso.anchorPrefix "/arithmetic#"

#doc (Manual) "Arithmetic Notes" =>
%%%
tag := "/arithmetic#"
%%%

# Addition
%%%
tag := "/arithmetic#sec:addition"
%%%

:::definition "def:zero"
*Definition 1*.  _Zero is the smallest natural number._
:::

:::lemma_ "lem:zero"
*Lemma 2* (Right identity).  _For every $`n \in \mathbb{N}`, $`n + 0 = n`._
:::

:::theorem "thm:succ"
*Theorem 3* (Successor law).  _By Lemma {span (reference := "lem:zero") («reference-type» := "ref")}[{bpref "lem:zero"}[2]] and Section {span (reference := "sec:addition") («reference-type» := "ref")}[{ref "/arithmetic#sec:addition"}[1]], every $`n \in \mathbb{N}` satisfies $`n + 1 = \operatorname{succ}(n)`._
:::

:::proof "thm:succ"
_Proof._ This follows immediately from the recursive definition of addition. ◻
:::

:::div "rem:order" +remark
_Remark 1_.  Notice how the proof above is automatically bound to Theorem {span (reference := "thm:succ") («reference-type» := "ref")}[{bpref "thm:succ"}[3]].[^1]
:::

[^1]: Nested proofs inside a theorem environment are also supported.
