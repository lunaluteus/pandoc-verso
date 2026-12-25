--- Pandoc 3 Custom Lua Reader for LaTeX documents using `thebibliography`.
---
--- Pandoc's built-in LaTeX reader discards `\bibitem` keys and optional labels
--- (see jgm/pandoc#11779), leaving `\cite` commands as raw LaTeX fallbacks
--- disconnected from bibliography entries.
---
--- This reader wraps Pandoc's native LaTeX reader so that:
---   1. `\begin{thebibliography}...\end{thebibliography}` entries retain their
---      `\bibitem[label]{key}` labels and `ref-<key>` anchors inside a standard
---      `Div#refs.references.csl-bib-body` / `Div#ref-<key>.csl-entry` tree.
---   2. `\cite` commands referencing those keys resolve into clickable
---      `#ref-<key>` intra-document links with preserved prefixes and suffixes.
---   3. Preamble macros (`\newcommand`, etc.) still expand inside labels and
---      bibliography entries because Pandoc parses the entire document in one pass.
---
--- Usage:
---   pandoc --from=filters/latex-thebibliography.lua --to=filters/verso-blueprint.lua paper.tex
---   pandoc --from=filters/latex-thebibliography.lua --to=json paper.tex -o paper.json

Extensions = pandoc.format.extensions("latex")

local VERBATIM_ENVS = {
  verbatim = true,
  ["verbatim*"] = true,
  Verbatim = true,
  ["Verbatim*"] = true,
  lstlisting = true,
  minted = true,
  comment = true,
  filecontents = true,
  ["filecontents*"] = true,
}

local function is_escaped(src, pos)
  local count = 0
  local i = pos - 1
  while i >= 1 and src:sub(i, i) == "\\" do
    count = count + 1
    i = i - 1
  end
  return (count % 2) == 1
end

local function is_letter(ch)
  return ch ~= "" and ch:match("^[A-Za-z@]$") ~= nil
end

local function skip_comment(src, i)
  local nl = src:find("\n", i, true)
  if nl then
    return nl + 1
  end
  return #src + 1
end

local function skip_ws_and_comments(src, i)
  local n = #src
  while i <= n do
    local ch = src:sub(i, i)
    if ch == " " or ch == "\t" or ch == "\r" or ch == "\n" then
      i = i + 1
    elseif ch == "%" and not is_escaped(src, i) then
      i = skip_comment(src, i)
    else
      break
    end
  end
  return i
end

-- Skip `\verb<delim>...<delim>` or `\verb*<delim>...<delim>` starting at `i` (the `\`).
local function match_verb(src, i)
  local after
  if src:sub(i, i + 5) == "\\verb*" then
    after = i + 6
  elseif src:sub(i, i + 4) == "\\verb" and not is_letter(src:sub(i + 5, i + 5)) then
    after = i + 5
  else
    return nil
  end
  if after > #src then
    return nil
  end
  local delim = src:sub(after, after)
  if delim == "\n" or delim == "\r" then
    return nil
  end
  local close_pos = src:find(delim, after + 1, true)
  if close_pos then
    return close_pos + 1
  end
  return #src + 1
end

-- Match `\begin{name}` starting at `i` (the `\`). Returns `(env_name, next_pos)` or `nil`.
local function match_env_cmd(src, i, cmd)
  local prefix = "\\" .. cmd
  local plen = #prefix
  if src:sub(i, i + plen - 1) ~= prefix then
    return nil
  end
  if is_letter(src:sub(i + plen, i + plen)) then
    return nil
  end
  local j = skip_ws_and_comments(src, i + plen)
  if src:sub(j, j) ~= "{" then
    return nil
  end
  local close_pos = src:find("}", j + 1, true)
  if not close_pos then
    return nil
  end
  local name = src:sub(j + 1, close_pos - 1):match("^%s*(.-)%s*$")
  return name, close_pos + 1
end

local function find_verbatim_end(src, start_pos, env_name)
  local needle = "\\end{" .. env_name .. "}"
  local pos = src:find(needle, start_pos, true)
  if pos then
    return pos + #needle
  end
  return #src + 1
end

-- Read a balanced `{...}` or `[...]` group starting at `i`.
-- Inside `[...]`, nested `{...}` protects any `]` inside braces.
local function read_balanced(src, i, open_ch, close_ch)
  if src:sub(i, i) ~= open_ch then
    return nil, i
  end
  local n = #src
  local start_inner = i + 1
  local pos = start_inner
  local brace_depth = 0
  local bracket_depth = open_ch == "[" and 1 or 0
  if open_ch == "{" then
    brace_depth = 1
  end

  while pos <= n do
    local ch = src:sub(pos, pos)
    if ch == "\\" then
      pos = pos + 2
    elseif ch == "%" then
      pos = skip_comment(src, pos)
    elseif open_ch == "{" then
      if ch == "{" then
        brace_depth = brace_depth + 1
        pos = pos + 1
      elseif ch == "}" then
        brace_depth = brace_depth - 1
        if brace_depth == 0 then
          return src:sub(start_inner, pos - 1), pos + 1
        end
        pos = pos + 1
      else
        pos = pos + 1
      end
    else
      if ch == "{" then
        brace_depth = brace_depth + 1
        pos = pos + 1
      elseif ch == "}" then
        if brace_depth > 0 then
          brace_depth = brace_depth - 1
        end
        pos = pos + 1
      elseif brace_depth == 0 and ch == "[" then
        bracket_depth = bracket_depth + 1
        pos = pos + 1
      elseif brace_depth == 0 and ch == "]" then
        bracket_depth = bracket_depth - 1
        if bracket_depth == 0 then
          return src:sub(start_inner, pos - 1), pos + 1
        end
        pos = pos + 1
      else
        pos = pos + 1
      end
    end
  end
  return nil, i
end

-- Find the matching `\end{thebibliography}` outside comments and verbatim blocks.
-- Returns `(end_cmd_start, after_end_cmd)` or `nil`.
local function find_thebibliography_end(src, start_pos)
  local n = #src
  local i = start_pos
  local depth = 1
  while i <= n do
    local ch = src:sub(i, i)
    if ch == "%" and not is_escaped(src, i) then
      i = skip_comment(src, i)
    elseif ch == "\\" and not is_escaped(src, i) then
      local vnext = match_verb(src, i)
      if vnext then
        i = vnext
      else
        local bname, bnext = match_env_cmd(src, i, "begin")
        if bname then
          if VERBATIM_ENVS[bname] then
            i = find_verbatim_end(src, bnext, bname)
          elseif bname == "thebibliography" then
            depth = depth + 1
            i = bnext
          else
            i = bnext
          end
        else
          local ename, enext = match_env_cmd(src, i, "end")
          if ename == "thebibliography" then
            depth = depth - 1
            if depth == 0 then
              return i, enext
            end
            i = enext
          elseif ename then
            i = enext
          else
            i = i + 2
          end
        end
      end
    else
      i = i + 1
    end
  end
  return nil, nil
end

-- Parse all top-level `\bibitem[opt]{key}` entries inside a `thebibliography` body.
local function parse_thebibliography_body(body)
  local n = #body
  local i = 1
  local brace_depth = 0
  local raw_entries = {}

  while i <= n do
    local ch = body:sub(i, i)
    if ch == "%" and not is_escaped(body, i) then
      i = skip_comment(body, i)
    elseif ch == "\\" and not is_escaped(body, i) then
      local vnext = match_verb(body, i)
      if vnext then
        i = vnext
      else
        local bname, bnext = match_env_cmd(body, i, "begin")
        if bname and VERBATIM_ENVS[bname] then
          i = find_verbatim_end(body, bnext, bname)
        elseif brace_depth == 0
          and body:sub(i, i + 7) == "\\bibitem"
          and not is_letter(body:sub(i + 8, i + 8))
        then
          local cmd_start = i
          local j = skip_ws_and_comments(body, i + 8)
          local opt_tex = nil
          if body:sub(j, j) == "[" then
            local opt, next_j = read_balanced(body, j, "[", "]")
            if opt == nil then
              pandoc.log.warn("malformed optional label in \\bibitem; leaving thebibliography unchanged")
              return nil
            end
            opt_tex = opt
            j = skip_ws_and_comments(body, next_j)
          end
          if body:sub(j, j) ~= "{" then
            pandoc.log.warn("missing {key} in \\bibitem; leaving thebibliography unchanged")
            return nil
          end
          local raw_key, body_start = read_balanced(body, j, "{", "}")
          if raw_key == nil then
            pandoc.log.warn("unclosed {key} in \\bibitem; leaving thebibliography unchanged")
            return nil
          end
          local key = raw_key:match("^%s*(.-)%s*$")
          raw_entries[#raw_entries + 1] = {
            cmd_start = cmd_start,
            key = key,
            opt_tex = opt_tex,
            body_start = body_start,
          }
          i = body_start
        else
          i = i + 2
        end
      end
    elseif ch == "{" and not is_escaped(body, i) then
      brace_depth = brace_depth + 1
      i = i + 1
    elseif ch == "}" and not is_escaped(body, i) then
      if brace_depth > 0 then
        brace_depth = brace_depth - 1
      end
      i = i + 1
    else
      i = i + 1
    end
  end

  if #raw_entries == 0 then
    return nil
  end

  local items = {}
  local enumiv = 0
  for idx, entry in ipairs(raw_entries) do
    local body_end = idx < #raw_entries and (raw_entries[idx + 1].cmd_start - 1) or n
    local item_body = body:sub(entry.body_start, body_end)
    local default_label = nil
    if entry.opt_tex == nil then
      enumiv = enumiv + 1
      default_label = tostring(enumiv)
    end
    items[#items + 1] = {
      key = entry.key,
      opt_tex = entry.opt_tex,
      default_label = default_label,
      body_tex = item_body,
    }
  end
  return items
end

-- Locate `\begin{document}` outside comments and verbatim blocks so preamble
-- macro definitions (e.g. `\renewenvironment{thebibliography}`) are untouched.
local function find_document_body_start(src)
  local n = #src
  local i = 1
  while i <= n do
    local ch = src:sub(i, i)
    if ch == "%" and not is_escaped(src, i) then
      i = skip_comment(src, i)
    elseif ch == "\\" and not is_escaped(src, i) then
      local vnext = match_verb(src, i)
      if vnext then
        i = vnext
      else
        local bname, bnext = match_env_cmd(src, i, "begin")
        if bname == "document" then
          return bnext
        elseif bname and VERBATIM_ENVS[bname] then
          i = find_verbatim_end(src, bnext, bname)
        else
          i = i + 2
        end
      end
    else
      i = i + 1
    end
  end
  return 1
end

-- Rewrite `\begin{thebibliography}...\end{thebibliography}` environments into
-- Pandoc-parsable sentinel environments while recording keys/labels in Lua.
local function rewrite_latex(src)
  local out = {}
  local bib_blocks = {}
  local n = #src
  local i = find_document_body_start(src)
  local last_copied = 1

  while i <= n do
    local ch = src:sub(i, i)
    if ch == "%" and not is_escaped(src, i) then
      i = skip_comment(src, i)
    elseif ch == "\\" and not is_escaped(src, i) then
      local vnext = match_verb(src, i)
      if vnext then
        i = vnext
      else
        local ename, _ = match_env_cmd(src, i, "end")
        if ename == "document" then
          break
        end
        local bname, bnext = match_env_cmd(src, i, "begin")
        if bname and VERBATIM_ENVS[bname] then
          i = find_verbatim_end(src, bnext, bname)
        elseif bname == "thebibliography" then
          local end_start, after_end = find_thebibliography_end(src, bnext)
          if end_start == nil then
            i = bnext
          else
            -- Skip optional `[...]` and standard `{widest-label}` argument.
            local body_start = skip_ws_and_comments(src, bnext)
            if src:sub(body_start, body_start) == "[" then
              local _, next_p = read_balanced(src, body_start, "[", "]")
              body_start = skip_ws_and_comments(src, next_p)
            end
            if src:sub(body_start, body_start) == "{" then
              local _, next_p = read_balanced(src, body_start, "{", "}")
              body_start = next_p
            end

            local body = src:sub(body_start, end_start - 1)
            local items = parse_thebibliography_body(body)
            if items and #items > 0 then
              out[#out + 1] = src:sub(last_copied, i - 1)
              bib_blocks[#bib_blocks + 1] = items

              local rep = { "\n\\begin{pandocversobib}\n" }
              for _, item in ipairs(items) do
                rep[#rep + 1] = "\\begin{pandocversobibitem}\n"
                if item.opt_tex ~= nil then
                  rep[#rep + 1] = "\\begin{pandocversobiblabel}\n"
                    .. item.opt_tex
                    .. "\n\\end{pandocversobiblabel}\n"
                end
                rep[#rep + 1] = item.body_tex .. "\n"
                rep[#rep + 1] = "\\end{pandocversobibitem}\n"
              end
              rep[#rep + 1] = "\\end{pandocversobib}\n"
              out[#out + 1] = table.concat(rep)

              last_copied = after_end
              i = after_end
            else
              i = after_end
            end
          end
        else
          i = i + 2
        end
      end
    else
      i = i + 1
    end
  end

  if #bib_blocks == 0 then
    return src, bib_blocks
  end
  out[#out + 1] = src:sub(last_copied)
  return table.concat(out), bib_blocks
end

local function clone_inlines(inlines)
  return pandoc.Inlines(inlines):clone()
end

local function flatten_blocks_to_inlines(blocks)
  local inlines = pandoc.Inlines({})
  for idx, blk in ipairs(blocks) do
    if blk.t == "Para" or blk.t == "Plain" then
      if #inlines > 0 then
        inlines:insert(pandoc.Space())
      end
      inlines:extend(blk.content)
    elseif blk.t == "Div" then
      local sub = flatten_blocks_to_inlines(blk.content)
      if #sub > 0 then
        if #inlines > 0 then
          inlines:insert(pandoc.Space())
        end
        inlines:extend(sub)
      end
    end
  end
  return inlines
end

local function encode_fragment(id)
  return (id:gsub("%%", "%%25"):gsub("#", "%%23"):gsub(" ", "%%20"))
end

local function starts_with_punct(inlines)
  if #inlines == 0 then
    return false
  end
  local first = inlines[1]
  if first.t == "Str" then
    return first.text:match("^[,;.:]") ~= nil
  end
  return false
end

local function has_class(el, cls)
  for _, c in ipairs(el.classes) do
    if c == cls then
      return true
    end
  end
  return false
end

function Reader(input, opts)
  local src = tostring(input)
  local rewritten, bib_blocks = rewrite_latex(src)
  local doc = pandoc.read(rewritten, { format = "latex", extensions = opts.extensions }, opts)
  if #bib_blocks == 0 then
    return doc
  end

  local bib_cursor = 0
  local bib_map = {}

  -- Pass 1: Reconstruct `Div#refs` / `Div#ref-<key>` blocks and build lookup map.
  doc = doc:walk({
    Div = function(el)
      if not has_class(el, "pandocversobib") then
        return nil
      end
      bib_cursor = bib_cursor + 1
      local items = bib_blocks[bib_cursor]
      if not items then
        return nil
      end

      local entry_divs = pandoc.Blocks({})
      local item_cursor = 0

      for _, child in ipairs(el.content) do
        if child.t == "Div" and has_class(child, "pandocversobibitem") then
          item_cursor = item_cursor + 1
          local meta = items[item_cursor]
          if meta then
            local body_blocks = pandoc.Blocks({})
            local label_inlines = nil
            for _, blk in ipairs(child.content) do
              if label_inlines == nil and blk.t == "Div" and has_class(blk, "pandocversobiblabel") then
                label_inlines = flatten_blocks_to_inlines(blk.content)
              else
                body_blocks:insert(blk)
              end
            end
            if label_inlines == nil or #label_inlines == 0 then
              label_inlines = pandoc.Inlines({ pandoc.Str(meta.default_label or meta.key) })
            end

            -- Prepend `[label] ` to the entry's first paragraph/plain block.
            local prefix = pandoc.Inlines({ pandoc.Str("[") })
            prefix:extend(clone_inlines(label_inlines))
            prefix:insert(pandoc.Str("]"))
            if #body_blocks > 0 and (body_blocks[1].t == "Para" or body_blocks[1].t == "Plain") then
              prefix:insert(pandoc.Space())
              prefix:extend(body_blocks[1].content)
              body_blocks[1].content = prefix
            else
              body_blocks:insert(1, pandoc.Para(prefix))
            end

            local anchor_id = ""
            if meta.key ~= "" then
              if bib_map[meta.key] ~= nil then
                pandoc.log.warn("duplicate \\bibitem key '" .. meta.key .. "'")
              else
                anchor_id = "ref-" .. meta.key
                bib_map[meta.key] = {
                  anchor = anchor_id,
                  label = label_inlines,
                }
              end
            end

            entry_divs:insert(pandoc.Div(body_blocks, pandoc.Attr(anchor_id, { "csl-entry" }, {})))
          end
        end
      end

      local refs_id = bib_cursor == 1 and "refs" or ""
      return pandoc.Div(entry_divs, pandoc.Attr(refs_id, { "references", "csl-bib-body" }, {}))
    end,
  })

  if next(bib_map) == nil then
    return doc
  end

  -- Pass 2: Resolve `Cite` nodes against the extracted `thebibliography` map.
  doc = doc:walk({
    Cite = function(el)
      if #el.citations == 0 then
        return nil
      end
      local out = pandoc.Inlines({ pandoc.Str("[") })
      for idx, cit in ipairs(el.citations) do
        if idx > 1 then
          out:insert(pandoc.Str(","))
          out:insert(pandoc.Space())
        end
        if #cit.prefix > 0 then
          out:extend(clone_inlines(cit.prefix))
          out:insert(pandoc.Space())
        end

        local entry = bib_map[cit.id]
        if entry then
          out:insert(pandoc.Link(clone_inlines(entry.label), "#" .. encode_fragment(entry.anchor)))
        else
          pandoc.log.warn("unresolved citation key '" .. cit.id .. "'")
          out:insert(pandoc.Str(cit.id))
        end

        if #cit.suffix > 0 then
          if not starts_with_punct(cit.suffix) then
            out:insert(pandoc.Str(","))
            out:insert(pandoc.Space())
          end
          out:extend(clone_inlines(cit.suffix))
        end
      end
      out:insert(pandoc.Str("]"))
      return pandoc.Cite(out, el.citations)
    end,
  })

  return doc
end
