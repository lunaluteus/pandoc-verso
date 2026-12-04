---
title: Generic Verso Example
---

# Overview {#sec-overview}

This document demonstrates **Layer 1** (`verso.lua`) without Blueprint directives.

::: {#note-1 .callout role="note"}
Attributes on `Div` and [inline spans]{#sp-1 .highlight} are preserved symmetrically via `:::div` and `{span}`.
:::

- Supports _emphasis_, **bold**, `inline code`, and math $a^2 + b^2 = c^2$.
- Supports cross-references to [the overview](#sec-overview) and [the callout](#note-1).[^1]

| Feature | Layer |
| --- | --- |
| Generic blocks & inlines | Layer 1 |
| Theorems & proofs | Layer 2 |

[^1]: Footnotes are collected and emitted at the end of the chapter.
