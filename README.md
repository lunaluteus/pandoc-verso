# pandoc-verso

A pure, single-document **[Pandoc 3 Custom Lua Writer](https://pandoc.org/custom-writers.html)** that converts Pandoc AST directly into [Lean Verso](https://github.com/leanprover/verso) documents—no intermediate Markdown/Djot writer, no filesystem probing, and no hidden file-level options.

## Two-layer design

1. **`verso.lua` (Layer 1 — Generic Verso)**:
   Converts every standard Pandoc `Block`, `Inline`, `Link`, and `Meta` node into native Verso + `VersoManual` syntax, using only one symmetric custom container pair (`:::div` and `{span}`) to preserve attributes (`id`, `+class`, `(k := "v")`) and intra-document anchors.
2. **`verso-blueprint.lua` (Layer 2 — [VersoBlueprint](https://github.com/leanprover/verso-blueprint))**:
   Composes `verso.lua` directly and overrides only statement/proof `Div`s (`:::definition`, `:::lemma_`, `:::proposition`, `:::theorem`, `:::corollary`, `:::proof`) and intra-document statement `Link`s (`{bpref}`).

## Usage

Requires **Pandoc 3.x** (tested with Pandoc 3.14).

```sh
# Layer 1: generic Verso body
pandoc --from=json --to=verso.lua notes.json

# Layer 2: VersoBlueprint body
pandoc --from=json --to=verso-blueprint.lua notes.json

# Standalone Lean file (adds imports and #doc header)
pandoc --from=json --to=verso-blueprint.lua --standalone notes.json
```

You can also convert from Markdown or LaTeX directly through Pandoc:

```sh
pandoc --from=markdown --to=verso.lua example.md
```

## Minimal Lean companion

[`lean/PandocVerso/Markup.lean`](lean/PandocVerso/Markup.lean) (~75 lines) provides the single pair of Verso extensions used by the writer:

- `:::div` (block container)
- `{span}` (inline container)
- `pandocAnchor` domain registration for `id` attributes

## Specification, examples, and tests

- Full node-by-node specification with examples: [`docs/spec.md`](docs/spec.md)
- Human-readable examples double as golden tests, organized by Pandoc input format under [`examples/`](examples/):
  - [`examples/markdown/showcase/`](examples/markdown/showcase/) — comprehensive Markdown showcase (`input.md` → `expected.verso` & `blueprint-expected.verso`)
  - [`examples/markdown/chinese/`](examples/markdown/chinese/) — Chinese text, nested lists, citations, and nested footnotes
  - [`examples/tex/showcase/`](examples/tex/showcase/) — standalone LaTeX `amsthm` paper (`input.tex` → `expected.lean` & `blueprint-expected.lean`)
  - [`examples/quarto/showcase/`](examples/quarto/showcase/) — standalone Quarto document (`input.qmd` → `quarto render --to json` → `expected.lean` & `blueprint-expected.lean`)
  - [`examples/json/showcase/`](examples/json/showcase/) — Pandoc JSON AST sample (`input.json` → `expected.verso` & `blueprint-expected.verso`)
  - [`examples/edge-cases/`](examples/edge-cases/) — focused parser/escaping/error edge cases

```sh
python3 examples/test.py                # Run all golden tests (Pandoc + Quarto)
python3 examples/test.py --only pandoc  # Run only Pandoc tests (no Quarto needed)
python3 examples/test.py --only quarto  # Run only Quarto tests
python3 examples/test.py --update       # Refresh golden files after intentional changes
```

## License

MIT
