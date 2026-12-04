import PandocVerso.Markup

open Verso.Genre Verso.Genre.Manual PandocVerso

set_option pandocVerso.anchorPrefix "/notes#"

#doc (Manual) "Generic Verso Example" =>
%%%
tag := "/notes#"
%%%

# Overview
%%%
tag := "/notes#sec-overview"
%%%

This document demonstrates *Layer 1* (`verso.lua`) without Blueprint directives.

:::div "note-1" +callout (role := "note")
Attributes on `Div` and {span "sp-1" +highlight}[inline spans] are preserved symmetrically via `:::div` and `{span}`.
:::

- Supports _emphasis_, *bold*, `inline code`, and math $`a^2 + b^2 = c^2`.
- Supports cross-references to {ref "/notes#sec-overview"}[the overview] and {ref "/notes#note-1" (domain := pandocAnchor)}[the callout].[^1]

:::table +header
*
  * Feature
  * Layer
*
  * Generic blocks & inlines
  * Layer 1
*
  * Theorems & proofs
  * Layer 2
:::

[^1]: Footnotes are collected and emitted at the end of the chapter.
