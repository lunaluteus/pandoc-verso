# Pandoc AST to Verso Specification

`pandoc-verso` is a pure single-document **Pandoc 3 Custom Lua Writer** (`--to=verso.lua`, `--to=verso-blueprint.lua`) that converts a self-contained Pandoc AST directly into Lean Verso source text without routing through Markdown or Djot.

Cross-document assembly and multi-file link rewriting are intentionally out of scope (left to upper-layer tooling).

## Design principles

1. **Minimal Verso surface**: Target native Verso, `VersoManual`, and `VersoBlueprint` syntax. The only custom Verso extensions are one symmetric container pair—`:::div` (block) and `{span}` (inline)—defined in [`lean/PandocVerso/Markup.lean`](../lean/PandocVerso/Markup.lean).
2. **Two-layer composition**:
   - **Layer 1 (`verso.lua`)**: Pure generic Pandoc AST → Verso writer (zero filesystem access, zero hidden options).
   - **Layer 2 (`verso-blueprint.lua`)**: Composes `verso.lua` and overrides only statement/proof `Div`s and intra-document statement `Link`s (`{bpref}`).
3. **Transparent content**: Preserve authored/upstream text, numbering, and title spans verbatim.
4. **Strict intra-document references**: Every `#fragment` link emits a Verso reference so missing anchors fail the Verso build loudly.

## Output modes

Following standard Pandoc convention:

- **Default (fragment mode)**: Emits pure Verso markup (document body and footnotes), with no Lean `import`, `open`, or `#doc` header.
- **`-s` / `--standalone`**: Wraps the output in a minimal compilable Lean file header (`import`, `open`, and `#doc (Manual) "<title>" =>`, with `<title>` taken from `Meta.title` or the input filename stem).

## Container syntax (`:::div` and `{span}`)

An element is *attributed* if its `id` is non-empty, it has at least one class, or it has at least one key-value attribute.

- `id` → positional string argument `"id"` (registered directly in the `pandocAnchor` domain)
- each class → flag `+cls` (quoting non-identifiers as `+«cls»`)
- each attribute `(k, v)` → named argument `(k := "v")` (sorted by key; HTML event handler attributes starting with `on` raise a conversion error)

## Layer 1 (`verso.lua`): Standard Pandoc AST → Verso

### Blocks

| Pandoc `Block` | Verso output |
| --- | --- |
| `Plain`, `Para` | Ordinary paragraph (escaping leading block openers). |
| `BlockQuote` | Native blockquote (`> ` on first line, 2-space continuation indent). |
| `BulletList` | Native unordered list (`- ...`). |
| `OrderedList` | Native ordered list (`1. ...`), preserving start number. |
| `DefinitionList` | Native Verso definition list (`: term`, with `{span}[]` placeholder if body is empty). |
| `CodeBlock` | Plain fenced code block (```` ``` ````). If attributed, wrapped in `:::div`. |
| `RawBlock` | Plain fenced code block containing the raw text. |
| `Header` (top-level) | Native `#` heading (flattening skipped levels); emits `tag := "<id>"` if `id` is non-empty and `number := false` if class `unnumbered` is present. |
| `Header` (nested) | Bold paragraph (`*...*`). If attributed, wrapped in `{span}`. |
| `Div` | `:::div` if attributed; otherwise unwrap children. |
| `Figure` | Children followed by caption blocks. If attributed, wrapped in `:::div`. |
| `Table` | `VersoManual` `:::table` (`+header` if header row present), preceded by caption blocks. If attributed, wrapped in `:::div`. Column alignments/widths ignored; spanning cells, multiple bodies, footers, or empty tables raise an error. |
| `LineBlock` | One paragraph per line. |
| `HorizontalRule` | Omitted. |

### Inlines

| Pandoc `Inline` | Verso output |
| --- | --- |
| `Str`, `Space`, `SoftBreak` | Escaped Verso text, space, soft break. |
| `Emph`, `Strong` | `_..._` and `*...*` (hoisting leading/trailing whitespace outside delimiters). |
| `Code` | Backtick-fenced inline code. If attributed, wrapped in `{span}`. |
| `RawInline` | Backtick-fenced inline code containing the raw text. |
| `Math` | `` $`...` `` (`InlineMath`) / `` $$`...` `` (`DisplayMath`). |
| `Quoted` | `‘...’` (`SingleQuote`) / `“...”` (`DoubleQuote`). |
| `Cite` | Unwrap and convert rendered inline content. |
| `Image` | `![alt](url)` (newlines in `alt` collapsed to spaces). Non-empty `title` is preserved as `(title := "...")`. If attributed (beyond `alt`/`width`/`height`), wrapped in `{span}`. |
| `Note` | Verso footnote `[^n]` with definition `[^n]: ...` at document end (multi-paragraph notes flattened to inlines). |
| `Span` | `{span}` if attributed; otherwise unwrap children. |
| `LineBreak` | Degraded to a space. |
| `Superscript`, `Subscript`, `Strikeout`, `Underline`, `SmallCaps` | Unwrap child inlines (formatting dropped). |
| `Link` | See table below. Non-empty `title` is preserved as `(title := "...")`. If attributed, wrapped in `{span}`. |

Adjacent backtick-delimited inline spans (such as two consecutive `Code`/`RawInline` elements, or `Math` immediately followed by `Code`) are separated by a space so Verso's lexer does not merge touching backticks.

### Links and cross-references

Only `#fragment` destinations are treated as intra-document cross-references. All other destinations (external URLs, relative files, assets) emit ordinary `[text](url)` links verbatim.

| Destination | Verso output |
| --- | --- |
| `#sec-*` or `#sec:*` | `{ref "<id>"}[text]` |
| Any other `#<id>` | `{ref "<id>" (domain := pandocAnchor)}[text]` |
| Anything else | `[text](url)` (falls back to escaped `url` if `text` is empty) |

## Layer 2 (`verso-blueprint.lua`): VersoBlueprint specialization

Composes `verso.lua` and overrides:

- **Statements**: `Div` with `id` prefix (`def`/`lem`/`prp`/`thm`/`cor` + `-`/`:`) or `classes` (`definition`/`lemma`/`proposition`/`corollary`/`theorem`, specific subclass first) → `:::definition`, `:::lemma_`, `:::proposition`, `:::theorem`, `:::corollary`. Empty `id` raises an error. Content is converted transparently.
- **Proofs**: `Div` with class `proof` (and not `remark` or `solution`) → `:::proof "<preceding-statement-id>"`. Proofs nested inside a statement are emitted immediately after that statement. A proof with no preceding statement raises an error.
- **Statement links**: Intra-document `#fragment` links with a statement prefix (`def`/`lem`/`prp`/`thm`/`cor` + `-`/`:`) → `{bpref "<id>"}[text]`.
