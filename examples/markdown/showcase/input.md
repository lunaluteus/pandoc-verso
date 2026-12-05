---
title: Pandoc to Verso Showcase
---

# Overview {#sec-overview}

### Skipped Heading Level {#sec-sub .unnumbered}

This showcase covers _emphasis_, **bold**, ``a`b``, `def`{.kw}, `<b>raw</b>`{=html}, inline math $a^2 + b^2 = c^2$, and display math:

$$\sum_{i=1}^n i = \frac{n(n+1)}{2}$$

Quoted "double" and 'single' text, plus stripped formatting: x^2^ y~i~ ~~old~~ [u]{.underline} [sc]{.smallcaps}\
after a hard break.

| Line block 1
| Line block 2

---

# Containers, Lists, and Tables {#sec-blocks}

::: {#note-1 .callout role="note"}
## Nested Heading {#nested-h}

Attributes on `Div` and [inline spans]{#sp-1 .highlight} are preserved symmetrically.
:::

> A blockquote with a nested code block.
>
> ```
> let x := 1
> ```

- First bullet
- Second bullet

3. Third item
4. Fourth item

Group
: A set equipped with an associative binary operation, identity, and inverses.

``` {#cb1 .python line="1"}
print(1)
```

```{=html}
<div>raw block</div>
```

![A figure caption](assets/a.svg){#fig-1 alt="Alt text" width="50%"}

| Feature | Layer |
| --- | --- |
| Generic blocks & inlines | Layer 1 |
| Theorems & proofs | Layer 2 |

: Feature matrix {#tbl-1}

# Statements, Proofs, and References {#sec-math}

::: {#def-zero .theorem .definition}
[**Definition 1**]{.theorem-title} Zero is the smallest natural number.
:::

:::: {#thm-succ .theorem}
[**Theorem 1**]{.theorem-title} Every natural number $n$ satisfies $n + 0 = n$.

::: {.proof}
[_Proof._]{.proof-title} By induction on $n$.
:::
::::

::: {#rem-1 .proof .remark}
See [the overview](#sec-overview), [Theorem 1](#thm-succ), [the callout](#note-1), [external](https://example.com), [other file](other.qmd#lem-zero), and [Wikipedia](https://en.wikipedia.org/wiki/Ring_(mathematics)).[^1]
:::

[^1]: Footnote first paragraph.

    Footnote second paragraph.
