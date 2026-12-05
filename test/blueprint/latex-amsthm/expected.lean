import VersoBlueprint
import PandocVerso.Markup

open Verso.Genre Verso.Genre.Manual Informal PandocVerso

#doc (Manual) "Paper" =>

# Main
%%%
tag := "sec:main"
%%%

:::lemma_ "lem:aux"
*Lemma 1*.  _For all $`n`, $`n + 0 = n`._
:::

:::theorem "thm:main"
*Theorem 2* (Main).  _By Lemma {span (reference := "lem:aux") («reference-type» := "ref")}[{bpref "lem:aux"}[1]], see Section {span (reference := "sec:main") («reference-type» := "ref")}[{ref "sec:main"}[1]]._
:::

:::proof "thm:main"
_Proof._ Trivial. ◻
:::

:::div "rem:note" +remark
_Remark 1_.  Note.[^1]
:::

[^1]: Foot.
