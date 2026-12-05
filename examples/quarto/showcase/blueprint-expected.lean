import VersoBlueprint
import PandocVerso.Markup

open Verso.Genre Verso.Genre.Manual Informal PandocVerso

#doc (Manual) "Arithmetic Notes" =>

# Addition
%%%
tag := "sec-addition"
%%%

:::definition "def-zero"
{span +«theorem-title»}[*Definition 1*] Zero is the smallest natural number.
:::

:::lemma_ "lem-zero"
{span +«theorem-title»}[*Lemma 1 (Right identity with _zero_)*] For every natural number $`n`, $`n + 0 = n`.
:::

:::theorem "thm-successor"
{span +«theorem-title»}[*Theorem 1*] For every natural number $`n`, $`n + 1` is its successor.
:::

:::proof "thm-successor"
{span +«proof-title»}[_Proof_. ]This follows from the recursive definition of addition.
:::

:::proposition "prp-two"
{span +«theorem-title»}[*Proposition 1*] Two is the successor of one.
:::

:::proof "prp-two"
{span +«proof-title»}[_Proof_. ]Evaluate the successor of one.
:::

:::div "rem-reading" +proof +remark
{span +«proof-title»}[_Remark 1_. ]See {span +«quarto-xref»}[{bpref "lem-zero"}[Lemma 1]], {span +«quarto-xref»}[{ref "sec-addition"}[Section 1]], and Euclid ({ref "ref-euclid" (domain := pandocAnchor)}[1908]).[^1]
:::

- An _emphasized_ item.
- A *strongly marked* item.

:::table +header
*
  * Point
  * Count
*
  * The pair
  * 2
:::

::::div "refs" +references +«csl-bib-body» +«hanging-indent»
:::div "ref-euclid" +«csl-entry»
Euclid. 1908. _Elements_. Cambridge University Press.
:::
::::

[^1]: The {ref "sec-addition"}[addition section] fixes the notation.
