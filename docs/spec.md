# Pandoc AST to Verso Specification

`pandoc-verso` is a Pandoc 3 Custom Lua Writer (`--to=verso.lua`, `--to=verso-blueprint.lua`) that converts Pandoc AST directly into Lean Verso source text without routing through Markdown or Djot.

## Design principles

1. **Minimal Verso surface**: Target native Verso, `VersoManual`, and `VersoBlueprint` syntax. The only custom Verso extensions are one symmetric container pair—`:::div` (block) and `{span}` (inline)—defined in [`lean/PandocVerso/Markup.lean`](../lean/PandocVerso/Markup.lean).
2. **Two-layer composition**:
   - **Layer 1 (`verso.lua`)**: Pure generic Pandoc AST → Verso writer.
   - **Layer 2 (`verso-blueprint.lua`)**: Composes `verso.lua` and overrides only statement/proof `Div`s and statement `Link`s (`{bpref}`).
3. **Transparent content**: Preserve authored/upstream text, numbering, and title spans verbatim.
4. **Strict references**: Document-internal links always emit Verso references so missing anchors fail the Verso build loudly.

## Document metadata and anchor keys

Each chapter has a root-relative path with its document extension removed and a leading `/` (e.g. `notes.json` → `/notes`, `ch1/notes.json` → `/ch1/notes`).

- **Title**: Plain-text stringification of `Meta.title`, falling back to the filename stem.
- **Chapter tag**: `"/<doc>#"` (e.g. `"/notes#"`).
- **Anchor prefix**: In `--standalone` mode, emits `set_option pandocVerso.anchorPrefix "/<doc>#"`.

## Container syntax (`:::div` and `{span}`)

An element is *attributed* if its `id` is non-empty, it has at least one class, or it has at least one key-value attribute.

- `id` → positional string argument `"id"`
- each class → flag `+cls` (quoting non-identifiers as `+«cls»`)
- each attribute `(k, v)` → named argument `(k := "v")` (sorted by key)

## Layer 1 (`verso.lua`): Standard Pandoc AST → Verso

### Blocks

| Pandoc `Block` | Verso output |
| --- | --- |
| `Plain`, `Para` | Ordinary paragraph (escaping leading block openers). |
| `BlockQuote` | Native blockquote (`> ...`). |
| `BulletList` | Native unordered list (`- ...`). |
| `OrderedList` | Native ordered list (`1. ...`), preserving start number. |
| `DefinitionList` | Native Verso definition list (`: term`). |
| `CodeBlock` | Plain fenced code block (```` ``` ````). If attributed, wrapped in `:::div`. |
| `RawBlock` | Plain fenced code block containing the raw text. |
| `Header` (top-level) | Native `#` heading (flattening skipped levels); emits `tag := "/<doc>#<id>"` if `id` is non-empty and `number := false` if class `unnumbered` is present. |
| `Header` (nested) | Bold paragraph (`*...*`). If attributed, wrapped in `{span}`. |
| `Div` | `:::div` if attributed; otherwise unwrap children. |
| `Figure` | Children followed by caption blocks. If attributed, wrapped in `:::div`. |
| `Table` | `VersoManual` `:::table` (`+header` if header row present) alongside caption blocks. If attributed, wrapped in `:::div`. Column alignments/widths ignored; spanning cells, multiple bodies, footers, or empty tables raise an error. |
| `LineBlock` | One paragraph per line. |
| `HorizontalRule` | Omitted. |

### Inlines

| Pandoc `Inline` | Verso output |
| --- | --- |
| `Str`, `Space`, `SoftBreak` | Escaped Verso text, space, soft break. |
| `Emph`, `Strong` | `_..._` and `*...*`. |
| `Code` | Backtick-fenced inline code. If attributed, wrapped in `{span}`. |
| `RawInline` | Backtick-fenced inline code containing the raw text. |
| `Math` | `` $`...` `` (`InlineMath`) / `` $$`...` `` (`DisplayMath`). |
| `Quoted` | `‘...’` (`SingleQuote`) / `“...”` (`DoubleQuote`). |
| `Cite` | Unwrap and convert rendered inline content. |
| `Image` | `![alt](url)` (local asset normalized to `/<asset-path>`). If attributed (beyond presentation attrs `alt`/`fig-alt`/`width`/`height`), wrapped in `{span}`. |
| `Note` | Verso footnote `[^n]` with definition `[^n]: ...` at chapter end (multi-paragraph notes flattened to inlines). |
| `Span` | `{span}` if attributed; otherwise unwrap children. |
| `LineBreak` | Degraded to a space. |
| `Superscript`, `Subscript`, `Strikeout`, `Underline`, `SmallCaps` | Unwrap child inlines (formatting dropped). |
| `Link` | See table below. If attributed (beyond destination), wrapped in `{span}`. |

### Links and cross-references

| Destination | Verso output |
| --- | --- |
| Whole chapter (`/<doc>`) | `{ref "/<doc>#"}[text]` |
| Section (`sec-` or `sec:` fragment) | `{ref "/<doc>#<id>"}[text]` |
| Other document fragment | `{ref "/<doc>#<id>" (domain := pandocAnchor)}[text]` |
| External URL or bundle asset | `[text](url)` (local asset normalized to `/<asset-path>`) |

## Layer 2 (`verso-blueprint.lua`): VersoBlueprint specialization

Composes `verso.lua` and overrides:

- **Statements**: `Div` with `id` prefix (`def`/`lem`/`prp`/`thm`/`cor` + `-`/`:`) or `classes` (`definition`/`lemma`/`proposition`/`corollary`/`theorem`, specific subclass first) → `:::definition`, `:::lemma_`, `:::proposition`, `:::theorem`, `:::corollary`. Empty `id` raises an error. Content is converted transparently.
- **Proofs**: `Div` with class `proof` (and not `remark` or `solution`) → `:::proof "<preceding-statement-id>"`. Proofs nested inside a statement are emitted immediately after that statement. A proof with no preceding statement raises an error.
- **Statement links**: Document links with a statement fragment (`def`/`lem`/`prp`/`thm`/`cor` + `-`/`:`) → `{bpref "<id>"}[text]`.
