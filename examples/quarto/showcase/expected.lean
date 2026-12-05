import PandocVerso.Markup

open Verso.Genre Verso.Genre.Manual PandocVerso

#doc (Manual) "Arithmetic Notes" =>

# Addition
%%%
tag := "sec-addition"
%%%

:::div "def-zero" +theorem +definition
{span +«theorem-title»}[*Definition 1*] Zero is the smallest natural number.
:::

:::div "lem-zero" +theorem +lemma
{span +«theorem-title»}[*Lemma 1 (Right identity with _zero_)*] For every natural number $`n`, $`n + 0 = n`.
:::

::::div "thm-successor" +theorem
{span +«theorem-title»}[*Theorem 1*] For every natural number $`n`, $`n + 1` is its successor.

:::div +proof
{span +«proof-title»}[_Proof_. ]This follows from the recursive definition of addition.
:::
::::

:::div "prp-two" +theorem +proposition
{span +«theorem-title»}[*Proposition 1*] Two is the successor of one.
:::

:::div +proof
{span +«proof-title»}[_Proof_. ]Evaluate the successor of one.
:::

:::div "rem-reading" +proof +remark
{span +«proof-title»}[_Remark 1_. ]See {span +«quarto-xref»}[{ref "lem-zero" (domain := pandocAnchor)}[Lemma 1]], {span +«quarto-xref»}[{ref "sec-addition"}[Section 1]], and Euclid ({ref "ref-euclid" (domain := pandocAnchor)}[1908]).[^1]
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
