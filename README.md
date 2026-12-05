# pandoc-verso

A pure, single-document **Pandoc 3 Custom Lua Writer** that converts Pandoc AST directly into [Lean Verso](https://github.com/leanprover/verso) documents—no intermediate Markdown/Djot writer, no filesystem probing, and no hidden file-level options.

## Two-layer design

1. **`verso.lua` (Layer 1 — Generic Verso)**:
   Converts every standard Pandoc `Block`, `Inline`, `Link`, and `Meta` node into native Verso + `VersoManual` syntax, using only one symmetric custom container pair (`:::div` and `{span}`) to preserve attributes (`id`, `+class`, `(k := "v")`) and intra-document anchors.
2. **`verso-blueprint.lua` (Layer 2 — VersoBlueprint)**:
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

## Examples

- **Layer 1 (Markdown → Verso)**: [`examples/notes.md`](examples/notes.md) → [`examples/Notes.lean`](examples/Notes.lean)
- **Layer 2 (LaTeX `amsthm` → VersoBlueprint)**: [`examples/arithmetic.tex`](examples/arithmetic.tex) → [`examples/Arithmetic.lean`](examples/Arithmetic.lean)

## Specification & tests

- Full node-by-node specification: [`docs/spec.md`](docs/spec.md)
- File-based golden testcases live under [`test/verso/`](test/verso/) and [`test/blueprint/`](test/blueprint/) (`input.{json,md,tex}` + `expected.{verso,lean,err}`, optional `args.txt`):

```sh
python3 test/run.py           # Run all golden tests and example drift checks
python3 test/run.py --update  # Refresh golden files after intentional changes
```

## License

MIT
