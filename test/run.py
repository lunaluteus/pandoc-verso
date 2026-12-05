#!/usr/bin/env python3
"""Test suite for pandoc-verso (verso.lua and verso-blueprint.lua)."""

import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VERSO = ROOT / "verso.lua"
BLUEPRINT = ROOT / "verso-blueprint.lua"


def pandoc_cmd():
    if shutil.which("pandoc"):
        return ["pandoc"]
    if shutil.which("quarto"):
        return ["quarto", "pandoc"]
    raise RuntimeError("Neither 'pandoc' nor 'quarto' found in PATH")


def run_writer(writer: Path, ast: dict, *, filename="notes.json", standalone=False, extra_files=None, expect_fail=False):
    cmd = pandoc_cmd()
    with tempfile.TemporaryDirectory() as tmp:
        tmp_path = Path(tmp)
        target = tmp_path / filename
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(json.dumps(ast), encoding="utf-8")
        for rel, content in (extra_files or {}).items():
            p = tmp_path / rel
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text(content, encoding="utf-8")
        args = [*cmd, "--from=json", f"--to={writer}"]
        if standalone:
            args.append("--standalone")
        args.append(filename)
        proc = subprocess.run(args, cwd=tmp_path, text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        if expect_fail:
            assert proc.returncode != 0, f"Expected failure, but succeeded:\n{proc.stdout}"
            return proc.stderr
        assert proc.returncode == 0, f"Pandoc failed ({proc.returncode}):\n{proc.stderr}"
        return proc.stdout


def doc(blocks, meta=None):
    return {
        "pandoc-api-version": [1, 23, 1],
        "meta": meta or {},
        "blocks": blocks,
    }


def meta_str(s):
    return {"t": "MetaInlines", "c": [{"t": "Str", "c": s}]}


def attr(ident="", classes=None, kvs=None):
    return [ident, classes or [], kvs or []]


def para(*inlines):
    return {"t": "Para", "c": list(inlines)}


def plain(*inlines):
    return {"t": "Plain", "c": list(inlines)}


def s(text):
    return {"t": "Str", "c": text}


SP = {"t": "Space"}


def test_blocks_and_inlines():
    ast = doc(
        [
            {"t": "Header", "c": [1, attr("sec-intro"), [s("Intro")]]},
            {"t": "Header", "c": [3, attr("sec-sub", ["unnumbered"]), [s("Skipped"), SP, s("Level")]]},
            para(
                {"t": "Emph", "c": [s("em")]},
                SP,
                {"t": "Strong", "c": [s("bold")]},
                SP,
                {"t": "Code", "c": [attr(), "a`b"]},
                SP,
                {"t": "RawInline", "c": ["html", "<b>raw</b>"]},
                SP,
                {"t": "Math", "c": [{"t": "InlineMath"}, "x + y"]},
                SP,
                {"t": "Math", "c": [{"t": "DisplayMath"}, "z^2"]},
            ),
            para(
                {"t": "Quoted", "c": [{"t": "DoubleQuote"}, [s("hi")]]},
                SP,
                {"t": "Quoted", "c": [{"t": "SingleQuote"}, [s("lo")]]},
                SP,
                {"t": "Superscript", "c": [s("2")]},
                {"t": "Subscript", "c": [s("i")]},
                {"t": "Strikeout", "c": [s("old")]},
                {"t": "Underline", "c": [s("u")]},
                {"t": "SmallCaps", "c": [s("sc")]},
                {"t": "LineBreak"},
                s("next"),
            ),
            {"t": "LineBlock", "c": [[s("Line 1")], [s("Line 2")]]},
            {"t": "HorizontalRule"},
            {"t": "BlockQuote", "c": [para(s("Quoted"))]},
            {"t": "BulletList", "c": [[plain(s("one"))], [plain(s("two"))]]},
            {"t": "OrderedList", "c": [[3, {"t": "Decimal"}, {"t": "Period"}], [[plain(s("third"))], [plain(s("fourth"))]]]},
            {"t": "DefinitionList", "c": [[ [s("Term")], [[para(s("Def"))]] ]]},
            {"t": "CodeBlock", "c": [attr("cb1", ["python"], [["line", "1"]]), "print(1)\n"]},
            {"t": "RawBlock", "c": ["html", "<div>raw</div>"]},
        ],
        meta={"title": meta_str("Demo")},
    )
    out = run_writer(VERSO, ast, filename="ch1/notes.json")
    expected = """# Intro
%%%
tag := "/ch1/notes#sec-intro"
%%%

## Skipped Level
%%%
tag := "/ch1/notes#sec-sub"
number := false
%%%

_em_ *bold* ``a`b`` `<b>raw</b>` $`x + y` $$`z^2`

“hi” ‘lo’ 2ioldusc next

Line 1

Line 2

> Quoted

- one
- two

3. third
4. fourth

: Term

  Def

:::div "cb1" +python (line := "1")
```
print(1)
```
:::

```
<div>raw</div>
```
"""
    assert out == expected, f"Mismatch:\n--- GOT ---\n{out}\n--- EXPECTED ---\n{expected}"


def test_escaping_and_line_start():
    ast = doc([
        para(s("#not-heading"), SP, s("*star*"), SP, s("[br]"), SP, s("$1")),
        para(s("1."), SP, s("not-list")),
    ])
    out = run_writer(VERSO, ast)
    assert out == "\\#not-heading \\*star\\* \\[br\\] \\$1\n\n1\\. not-list\n", out


def test_div_span_symmetry_and_unwrapping():
    ast = doc([
        {"t": "Div", "c": [attr(), [para(s("unwrapped div"))]]},
        {"t": "Div", "c": [attr("box-1", ["note-box"], [["role", "aside"]]), [
            {"t": "Header", "c": [2, attr("nested-h"), [s("Nested")]]},
            para(
                {"t": "Span", "c": [attr(), [s("plain")]]},
                SP,
                {"t": "Span", "c": [attr("s1", ["hi-light"]), [s("tagged")]]},
                SP,
                {"t": "Code", "c": [attr("", ["kw"]), "def"]},
            ),
        ]]},
    ])
    out = run_writer(VERSO, ast)
    expected = """unwrapped div

:::div "box-1" +«note-box» (role := "aside")
{span "nested-h"}[*Nested*]

plain {span "s1" +«hi-light»}[tagged] {span +kw}[`def`]
:::
"""
    assert out == expected, f"Mismatch:\n{out}"


def test_figure_table_image_and_footnotes():
    ast = doc([
        {
            "t": "Figure",
            "c": [
                attr("fig-1"),
                [None, [plain(s("A caption"))]],
                [plain({"t": "Image", "c": [attr("", [], [["alt", "Alt text"], ["width", "50%"]]), [], ["assets/a.svg", ""]]})],
            ],
        },
        {
            "t": "Table",
            "c": [
                attr("tbl-1"),
                [None, [plain(s("Table cap"))]],
                [[{"t": "AlignLeft"}, {"t": "ColWidth", "c": 0.5}], [{"t": "AlignRight"}, {"t": "ColWidthDefault"}]],
                [attr(), [[attr(), [
                    [attr(), {"t": "AlignDefault"}, 1, 1, [plain(s("A"))]],
                    [attr(), {"t": "AlignDefault"}, 1, 1, [plain(s("B"))]],
                ]]]],
                [[attr(), 0, [], [[attr(), [
                    [attr(), {"t": "AlignDefault"}, 1, 1, [plain(s("1"))]],
                    [attr(), {"t": "AlignDefault"}, 1, 1, [plain(s("2"))]],
                ]]]]],
                [attr(), []],
            ],
        },
        para(s("Note"), {"t": "Note", "c": [para(s("First.")), para(s("Second."))]}),
    ])
    out = run_writer(VERSO, ast)
    expected = """:::div "fig-1"
![Alt text](/assets/a.svg)

A caption
:::

::::div "tbl-1"
Table cap

:::table +header
*
  * A
  * B
*
  * 1
  * 2
:::
::::

Note[^1]

[^1]: First. Second.
"""
    assert out == expected, f"Mismatch:\n{out}"


def test_links_layer1_vs_layer2():
    ast = doc([
        para(
            {"t": "Link", "c": [attr(), [s("ext")], ["https://example.com", ""]]},
            SP,
            {"t": "Link", "c": [attr(), [s("chap")], ["other.qmd", ""]]},
            SP,
            {"t": "Link", "c": [attr(), [s("sec")], ["other.qmd#sec-one", ""]]},
            SP,
            {"t": "Link", "c": [attr(), [s("lem")], ["other.qmd#lem-zero", ""]]},
            SP,
            {"t": "Link", "c": [attr("", ["quarto-xref"]), [s("fig")], ["#fig-1", ""]]},
        )
    ])
    out1 = run_writer(VERSO, ast, filename="sub/a.json")
    assert out1 == (
        '[ext](https://example.com) '
        '{ref "/sub/other#"}[chap] '
        '{ref "/sub/other#sec-one"}[sec] '
        '{ref "/sub/other#lem-zero" (domain := pandocAnchor)}[lem] '
        '{ref "/sub/a#fig-1" (domain := pandocAnchor)}[fig]\n'
    ), out1

    out2 = run_writer(BLUEPRINT, ast, filename="sub/a.json")
    assert out2 == (
        '[ext](https://example.com) '
        '{ref "/sub/other#"}[chap] '
        '{ref "/sub/other#sec-one"}[sec] '
        '{bpref "lem-zero"}[lem] '
        '{ref "/sub/a#fig-1" (domain := pandocAnchor)}[fig]\n'
    ), out2


def test_blueprint_statements_proofs_and_remarks():
    ast = doc([
        {
            "t": "Div",
            "c": [
                attr("thm-1", ["theorem"]),
                [
                    para({"t": "Span", "c": [attr("", ["theorem-title"]), [{"t": "Strong", "c": [s("Theorem 1")]}]]}, SP, s("Body.")),
                    {"t": "Div", "c": [attr("", ["proof"]), [para({"t": "Span", "c": [attr("", ["proof-title"]), [{"t": "Emph", "c": [s("Proof.")]}]]}, SP, s("QED."))]]},
                ],
            ],
        },
        {"t": "Div", "c": [attr("rem-1", ["proof", "remark"]), [para(s("Just a remark."))]]},
    ])
    out = run_writer(BLUEPRINT, ast, filename="notes.json", standalone=True)
    expected = """import VersoBlueprint
import PandocVerso.Markup

open Verso.Genre Verso.Genre.Manual Informal PandocVerso

set_option pandocVerso.anchorPrefix "/notes#"

#doc (Manual) "notes" =>
%%%
tag := "/notes#"
%%%

:::theorem "thm-1"
{span +«theorem-title»}[*Theorem 1*] Body.
:::

:::proof "thm-1"
{span +«proof-title»}[_Proof._] QED.
:::

:::div "rem-1" +proof +remark
Just a remark.
:::
"""
    assert out == expected, f"Mismatch:\n{out}"


def test_error_cases():
    # Unlabeled statement
    err = run_writer(BLUEPRINT, doc([{"t": "Div", "c": [attr("", ["theorem"]), [para(s("x"))]]}]), expect_fail=True)
    assert "unlabeled theorem" in err, err

    # Proof without preceding statement
    err = run_writer(BLUEPRINT, doc([{"t": "Div", "c": [attr("", ["proof"]), [para(s("x"))]]}]), expect_fail=True)
    assert "proof has no preceding statement" in err, err

    # Spanning table cell
    spanning_tbl = {
        "t": "Table",
        "c": [
            attr(),
            [None, []],
            [[{"t": "AlignDefault"}, {"t": "ColWidthDefault"}]],
            [attr(), []],
            [[attr(), 0, [], [[attr(), [[attr(), {"t": "AlignDefault"}, 2, 1, [plain(s("span"))]]]]]]],
            [attr(), []],
        ],
    }
    err = run_writer(VERSO, doc([spanning_tbl]), expect_fail=True)
    assert "spanning table cell" in err, err

    # Event handler attribute rejected
    err = run_writer(VERSO, doc([{"t": "Div", "c": [attr("", [], [["onclick", "alert(1)"]]), [para(s("x"))]]}]), expect_fail=True)
    assert "event handler" in err, err


def test_relative_parent_links_and_stdin_doc_path():
    ast = doc([
        para(
            {"t": "Link", "c": [attr(), [s("up")], ["../notes.qmd#lem-zero", ""]]},
            SP,
            {"t": "Link", "c": [attr(), [s("root")], ["/intro.qmd#sec-a", ""]]},
            SP,
            {"t": "Link", "c": [attr(), [s("wiki")], ["https://en.wikipedia.org/wiki/Ring_(mathematics)", ""]]},
        )
    ])
    out = run_writer(BLUEPRINT, ast, filename="sub/reading.json")
    assert out == (
        '{bpref "lem-zero"}[up] '
        '{ref "/intro#sec-a"}[root] '
        '[wiki](https://en.wikipedia.org/wiki/Ring_%28mathematics%29)\n'
    ), out

    # Stdin with -M doc-path override (and no title -> falls back to doc-path stem, never "-")
    cmd = pandoc_cmd()
    proc = subprocess.run(
        [*cmd, "--from=markdown", f"--to={VERSO}", "--standalone", "-M", "doc-path=ch2/custom"],
        input="# Hi {#sec-hi}\n\nSee [peer](peer.qmd#sec-p) and ![img](img/a.svg).\n",
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=True,
    )
    assert 'set_option pandocVerso.anchorPrefix "/ch2/custom#"' in proc.stdout, proc.stdout
    assert '#doc (Manual) "custom" =>' in proc.stdout, proc.stdout
    assert 'tag := "/ch2/custom#sec-hi"' in proc.stdout, proc.stdout
    assert '{ref "/ch2/peer#sec-p"}[peer]' in proc.stdout, proc.stdout
    assert '![img](/ch2/img/a.svg)' in proc.stdout, proc.stdout


def test_emph_strong_whitespace_and_empty():
    ast = doc([
        para(
            s("A"),
            {"t": "Emph", "c": [SP, s("hi"), SP]},
            {"t": "Strong", "c": [s("bold"), SP]},
            {"t": "Emph", "c": []},
            {"t": "Strong", "c": [SP]},
            s("Z"),
        )
    ])
    out = run_writer(VERSO, ast)
    assert out == "A _hi_ *bold*  Z\n", repr(out)


def test_latex_amsthm_end_to_end():
    cmd = pandoc_cmd()
    latex = r"""
\documentclass{article}
\usepackage{amsthm}
\newtheorem{theorem}{Theorem}
\newtheorem{lemma}[theorem]{Lemma}
\theoremstyle{remark}
\newtheorem{remark}{Remark}
\begin{document}
\section{Main}\label{sec:main}
\begin{lemma}\label{lem:aux}
For all $n$, $n + 0 = n$.
\end{lemma}
\begin{theorem}[Main]\label{thm:main}
By Lemma~\ref{lem:aux}, see Section~\ref{sec:main}.
\end{theorem}
\begin{proof}
Trivial.
\end{proof}
\begin{remark}\label{rem:note}
Note.\footnote{Foot.}
\end{remark}
\end{document}
"""
    proc = subprocess.run(
        [*cmd, "--from=latex", f"--to={BLUEPRINT}", "--standalone", "-M", "doc-path=paper"],
        input=latex,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=True,
    )
    out = proc.stdout
    assert '#doc (Manual) "paper" =>' in out, out
    assert 'tag := "/paper#sec:main"' in out, out
    assert ':::lemma_ "lem:aux"' in out, out
    assert ':::theorem "thm:main"' in out, out
    assert ':::proof "thm:main"' in out, out
    assert ':::div "rem:note" +remark' in out, out
    assert '{bpref "lem:aux"}[1]' in out, out
    assert '{ref "/paper#sec:main"}[1]' in out, out
    assert '[^1]: Foot.' in out, out


def test_nested_fences_and_multiline_list_items():
    ast = doc([
        {"t": "CodeBlock", "c": [attr("cb"), "```lean\n#check 1\n```\n"]},
        {"t": "Div", "c": [attr("outer", ["a"]), [
            {"t": "Div", "c": [attr("mid", ["b"]), [
                {"t": "Div", "c": [attr("inner", ["c"]), [para(s("deep"))]]},
            ]]},
        ]]},
        {"t": "BulletList", "c": [[para(s("first para")), para(s("second para"))]]},
    ])
    out = run_writer(VERSO, ast)
    expected = """:::div "cb"
````
```lean
#check 1
```
````
:::

:::::div "outer" +a
::::div "mid" +b
:::div "inner" +c
deep
:::
::::
:::::

- first para

  second para
"""
    assert out == expected, f"Mismatch:\n{out}"


def test_chinese_nested_lists_footnotes_and_cite():
    ast = doc(
        [
            {"t": "Header", "c": [1, attr("sec-zh"), [s("中文标题"), SP, {"t": "Emph", "c": [s("斜体")]}]]},
            para(
                s("中文"), {"t": "Emph", "c": [s("强调")]}, s("和"), {"t": "Strong", "c": [s("加粗")]}, s("。"),
                {"t": "Cite", "c": [[{"citationId": "euclid", "citationPrefix": [], "citationSuffix": [], "citationMode": {"t": "AuthorInText"}, "citationNoteNum": 1, "citationHash": 0}], [s("Euclid ("), {"t": "Link", "c": [attr(), [s("1908")], ["#ref-euclid", ""]]}, s(")")]]},
                {"t": "Note", "c": [para(s("外层脚注"), {"t": "Note", "c": [para(s("内层脚注"))]})]},
            ),
            {"t": "BulletList", "c": [
                [
                    para(s("Outer")),
                    {"t": "BulletList", "c": [[plain(s("Inner"))]]},
                    {"t": "OrderedList", "c": [[2, {"t": "Decimal"}, {"t": "Period"}], [[plain(s("Two"))]]]},
                ]
            ]},
            {"t": "Div", "c": [attr("refs", ["references"]), [
                {"t": "Div", "c": [attr("ref-euclid", ["csl-entry"]), [para(s("Euclid. 1908."))]]},
            ]]},
        ],
        meta={"title": meta_str("中文文档")},
    )
    out = run_writer(VERSO, ast, filename="zh.json")
    expected = """# 中文标题 _斜体_
%%%
tag := "/zh#sec-zh"
%%%

中文_强调_和*加粗*。Euclid ({ref "/zh#ref-euclid" (domain := pandocAnchor)}[1908])[^1]

- Outer

  - Inner

  2. Two

::::div "refs" +references
:::div "ref-euclid" +«csl-entry»
Euclid. 1908.
:::
::::

[^1]: 外层脚注[^2]

[^2]: 内层脚注
"""
    assert out == expected, f"Mismatch:\n{out}"


def test_examples_up_to_date():
    cmd = pandoc_cmd()
    examples_dir = ROOT / "examples"
    cases = [
        ("latex", BLUEPRINT, "arithmetic.tex", "Arithmetic.lean"),
        ("markdown", VERSO, "notes.md", "Notes.lean"),
    ]
    for fmt, writer, src, dst in cases:
        proc = subprocess.run(
            [*cmd, f"--from={fmt}", f"--to={writer}", "--standalone", src],
            cwd=examples_dir,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            check=True,
        )
        committed = (examples_dir / dst).read_text(encoding="utf-8")
        assert proc.stdout == committed, f"examples/{dst} is out of date"


def test_image_multiline_alt_headerless_table_and_nested_remark():
    ast = doc([
        para({"t": "Image", "c": [attr("", [], [["alt", "Line one\nLine two"]]), [], ["a.svg", ""]]}),
        {
            "t": "Table",
            "c": [
                attr(),
                [None, []],
                [[{"t": "AlignDefault"}, {"t": "ColWidthDefault"}], [{"t": "AlignDefault"}, {"t": "ColWidthDefault"}]],
                [attr(), []],
                [[attr(), 0, [], [[attr(), [
                    [attr(), {"t": "AlignDefault"}, 1, 1, [{"t": "BulletList", "c": [[plain(s("x"))], [plain(s("y"))]]}]],
                    [attr(), {"t": "AlignDefault"}, 1, 1, [{"t": "CodeBlock", "c": [attr(), "def f := 1\n"]}]],
                ]]]]],
                [attr(), []],
            ],
        },
        {
            "t": "Div",
            "c": [
                attr("thm-nest", ["theorem"]),
                [
                    para(s("Statement.")),
                    {"t": "Div", "c": [attr("rem-in", ["proof", "remark"]), [para(s("Inner remark."))]]},
                    {"t": "Div", "c": [attr("", ["proof"]), [para(s("Extracted proof."))]]},
                ],
            ],
        },
    ])
    out = run_writer(BLUEPRINT, ast)
    expected = """![Line one Line two](/a.svg)

:::table
*
  *
    - x
    - y
  *
    ```
    def f := 1
    ```
:::

::::theorem "thm-nest"
Statement.

:::div "rem-in" +proof +remark
Inner remark.
:::
::::

:::proof "thm-nest"
Extracted proof.
:::
"""
    assert out == expected, f"Mismatch:\n{out}"


def test_blockquote_nesting_empty_link_and_prefix_statements():
    ast = doc([
        {"t": "BlockQuote", "c": [
            para(s("First.")),
            {"t": "CodeBlock", "c": [attr(), "let x := 1\n"]},
            {"t": "Div", "c": [attr("qdiv", ["note"]), [para(s("Inside."))]]},
        ]},
        para({"t": "Link", "c": [attr(), [], ["https://example.com", ""]]}),
        {"t": "Div", "c": [attr("def:zero"), [para(s("Zero."))]]},
        {"t": "Div", "c": [attr("cor:one"), [para(s("One."))]]},
    ])
    out = run_writer(BLUEPRINT, ast)
    expected = """> First.

  ```
  let x := 1
  ```

  :::div "qdiv" +note
  Inside.
  :::

[https://example.com](https://example.com)

:::definition "def:zero"
Zero.
:::

:::corollary "cor:one"
One.
:::
"""
    assert out == expected, f"Mismatch:\n{out}"


def test_adjacent_backtick_inlines():
    ast = doc([
        para(
            {"t": "RawInline", "c": ["latex", "\\cite{A}"]},
            {"t": "RawInline", "c": ["latex", "\\cite{B}"]},
            SP,
            {"t": "Code", "c": [attr(), "x"]},
            {"t": "Code", "c": [attr(), "y"]},
            SP,
            {"t": "Math", "c": [{"t": "InlineMath"}, "n"]},
            {"t": "Code", "c": [attr(), "z"]},
        )
    ])
    out = run_writer(VERSO, ast)
    assert out == "`\\cite{A}` `\\cite{B}` `x` `y` $`n` `z`\n", repr(out)


def test_empty_cells_lists_deflist_and_non_ascii_anchors():
    ast = doc([
        {
            "t": "Table",
            "c": [
                attr(),
                [None, []],
                [[{"t": "AlignDefault"}, {"t": "ColWidthDefault"}], [{"t": "AlignDefault"}, {"t": "ColWidthDefault"}]],
                [attr(), [[attr(), [
                    [attr(), {"t": "AlignDefault"}, 1, 1, [plain(s("A"))]],
                    [attr(), {"t": "AlignDefault"}, 1, 1, [plain(s("B"))]],
                ]]]],
                [[attr(), 0, [], [[attr(), [
                    [attr(), {"t": "AlignDefault"}, 1, 1, []],
                    [attr(), {"t": "AlignDefault"}, 1, 1, [plain(s("val"))]],
                ]]]]],
                [attr(), []],
            ],
        },
        {"t": "BulletList", "c": [[], [plain(s("non-empty"))]]},
        {"t": "DefinitionList", "c": [[[s("empty-def")], [[]]]]},
        {"t": "Header", "c": [1, attr("sec-中文"), [s("中文节")]]},
        para({"t": "Link", "c": [attr(), [s("jump")], ["#sec-%E4%B8%AD%E6%96%87", ""]]}),
    ])
    out = run_writer(VERSO, ast, filename="edge.json")
    expected = """:::table +header
*
  * A
  * B
*
  *
  * val
:::

-
- non-empty

: empty-def

  {span}[]

# 中文节
%%%
tag := "/edge#sec-中文"
%%%

{ref "/edge#sec-中文"}[jump]
"""
    assert out == expected, f"Mismatch:\n{out}"


def main():
    tests = [
        test_blocks_and_inlines,
        test_escaping_and_line_start,
        test_div_span_symmetry_and_unwrapping,
        test_figure_table_image_and_footnotes,
        test_links_layer1_vs_layer2,
        test_blueprint_statements_proofs_and_remarks,
        test_error_cases,
        test_relative_parent_links_and_stdin_doc_path,
        test_emph_strong_whitespace_and_empty,
        test_latex_amsthm_end_to_end,
        test_nested_fences_and_multiline_list_items,
        test_chinese_nested_lists_footnotes_and_cite,
        test_image_multiline_alt_headerless_table_and_nested_remark,
        test_blockquote_nesting_empty_link_and_prefix_statements,
        test_adjacent_backtick_inlines,
        test_empty_cells_lists_deflist_and_non_ascii_anchors,
        test_examples_up_to_date,
    ]
    for fn in tests:
        fn()
        print(f"PASS {fn.__name__}")
    print(f"All {len(tests)} tests passed.")


if __name__ == "__main__":
    main()
