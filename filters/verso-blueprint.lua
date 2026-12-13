-- Pandoc 3 Custom Lua Writer for VersoBlueprint (Layer 2).
-- Composes `verso.lua` (Layer 1); see `docs/spec.md` for binding rules.
--
-- Usage:
--   pandoc --from=json --to=filters/verso-blueprint.lua notes.json
--   pandoc --from=json --to=filters/verso-blueprint.lua --standalone notes.json

local script_dir = debug.getinfo(1, "S").source:match("^@(.*/)") or "./"
local verso = dofile(script_dir .. "verso.lua")
local h = verso.helpers

-- Statement label prefixes (`thm-foo`, `lem:bar`) -> VersoBlueprint directive names.
local STATEMENTS = {
  def = "definition",
  prp = "proposition",
  lem = "lemma_",
  thm = "theorem",
  cor = "corollary",
}

-- Statement Div classes checked when no recognized prefix is present
-- (more specific subclasses listed before `theorem`).
local STATEMENT_CLASSES = {
  { "definition", "definition" },
  { "proposition", "proposition" },
  { "lemma", "lemma_" },
  { "corollary", "corollary" },
  { "theorem", "theorem" },
}

local function label_prefix(label)
  return label:match("^([a-z]+)[:-].+")
end

-- Determine whether a Div is a Blueprint statement (by label prefix or class).
local function statement_kind(block)
  local by_prefix = STATEMENTS[label_prefix(block.identifier)]
  if by_prefix then
    return by_prefix
  end
  for _, entry in ipairs(STATEMENT_CLASSES) do
    if block.classes:includes(entry[1]) then
      return entry[2]
    end
  end
  return nil
end

-- Quarto/LaTeX remark and solution blocks carry `.proof` alongside `.remark`/`.solution`;
-- exclude them so only genuine proofs bind to a Blueprint statement.
local function is_proof(block)
  return block.t == "Div"
    and block.classes:includes("proof")
    and not block.classes:includes("remark")
    and not block.classes:includes("solution")
end

-- Extract the target statement ID from a delayed proof's title element
-- (leading `Header`, or leading `Emph`/`Strong`/`Span.proof-title` in the first paragraph),
-- returning the first `#fragment` link pointing to an already-seen statement.
local function proof_title_target(div, seen_statements)
  local first_block = div.content[1]
  if not first_block then
    return nil
  end
  local title_inlines
  if first_block.t == "Header" then
    title_inlines = first_block.content
  elseif first_block.t == "Para" or first_block.t == "Plain" then
    local first_inline = first_block.content[1]
    if first_inline and (first_inline.t == "Emph" or first_inline.t == "Strong"
        or (first_inline.t == "Span" and first_inline.classes:includes("proof-title"))) then
      title_inlines = first_inline.content
    end
  end
  if not title_inlines then
    return nil
  end
  local target = nil
  pandoc.Inlines(title_inlines):walk({
    traverse = "topdown",
    Link = function(el)
      if target then
        return nil, false
      end
      local raw_frag = el.target:match("^#(.+)$")
      if raw_frag then
        local frag = h.unescape_url(raw_frag)
        if seen_statements[frag] then
          target = frag
          return nil, false
        end
      end
    end,
  })
  return target
end

-- Emit a `:::proof "<target>"` directive bound to `target`, or fall back to a plain
-- `:::div` with a warning if `target` already has a bound proof.
local function bind_proof(el, target, ctx, super)
  if ctx.proved_statements[target] then
    pandoc.log.warn("extra proof for already-proved statement '" .. target .. "'; keeping as div")
    return super(el)
  end
  assert(not ctx.repeating_cell, "cannot duplicate a Blueprint proof in a merged table cell")
  ctx.proved_statements[target] = true
  return h.make_directive(
    "proof " .. h.quote_lean_string(ctx.prefix_id(target)),
    ctx.render_blocks(el.content, false)
  )
end

local M = {}

function M.make_writer(overrides)
  overrides = overrides or {}
  local user_block = overrides.Block or {}
  local user_resolve_link = overrides.resolve_link

  return verso.make_writer({
    init = function(ctx)
      ctx.last_statement = nil
      ctx.statements = {} -- id -> statement kind (collected during pre-scan)
      ctx.seen_statements = {} -- id -> true (emitted so far during rendering)
      ctx.proved_statements = {} -- id -> true (already bound to a proof)
      if overrides.init then
        overrides.init(ctx)
      end
    end,

    -- Pre-scan hook: record every declared statement ID in document order (first wins).
    prescan_block = function(el, ctx)
      if el.t == "Div" and el.identifier ~= "" then
        local kind = statement_kind(el)
        if kind and ctx.statements[el.identifier] == nil then
          ctx.statements[el.identifier] = kind
        end
      end
      if overrides.prescan_block then
        overrides.prescan_block(el, ctx)
      end
    end,

    -- Non-empty non-statement blocks break adjacency for immediate unlabelled proofs.
    after_block = function(b, s, ctx)
      if s ~= "" and not (b.t == "Div" and statement_kind(b)) then
        ctx.last_statement = nil
      end
      if overrides.after_block then
        overrides.after_block(b, s, ctx)
      end
    end,

    standalone_header = overrides.standalone_header or function(ctx)
      return table.concat({
        "import VersoBlueprint",
        "import PandocVerso.Markup",
        "",
        "open Verso.Genre Verso.Genre.Manual Informal PandocVerso",
        "",
        "#doc (Manual) " .. h.quote_lean_string(ctx.title) .. " =>",
      }, "\n")
    end,

    -- Emit `{bpref}` for any statement declared in the document (forward or backward,
    -- prefixed or unprefixed; applying `id_prefix` to match the emitted declaration),
    -- or as an unprefixed prefix fallback for unresolved/external fragments.
    -- Non-statement anchors declared in the document delegate to Layer 1 (`super`).
    resolve_link = function(fragment, shown, ctx, super)
      if user_resolve_link then
        return user_resolve_link(fragment, shown, ctx, super)
      end
      if ctx.statements[fragment] ~= nil then
        return h.make_role("bpref " .. h.quote_lean_string(ctx.prefix_id(fragment)), shown)
      end
      if ctx.anchor_kinds[fragment] == nil and STATEMENTS[label_prefix(fragment)] then
        return h.make_role("bpref " .. h.quote_lean_string(fragment), shown)
      end
      return super(fragment, shown)
    end,

    Block = {
      Div = function(el, ctx, super)
        if user_block.Div then
          return user_block.Div(el, ctx, super)
        end
        local kind = statement_kind(el)
        if kind then
          assert(el.identifier ~= "", "unlabeled " .. kind .. " environment")
          if ctx.seen_statements[el.identifier] then
            pandoc.log.warn("duplicate statement '" .. el.identifier .. "'; keeping as div")
            ctx.last_statement = nil
            return super(pandoc.Div(el.content, pandoc.Attr("", el.classes, el.attributes)))
          end
          assert(not ctx.repeating_cell, "cannot duplicate an anchor in a merged table cell")
          if ctx.seen_anchors[el.identifier] then
            pandoc.log.warn("statement '" .. el.identifier .. "' shares id with an earlier anchor")
          else
            ctx.seen_anchors[el.identifier] = true
          end
          ctx.seen_statements[el.identifier] = true
          local body_blocks = {}
          local nested_proofs = {}
          for _, child in ipairs(el.content) do
            if is_proof(child) then
              nested_proofs[#nested_proofs + 1] = child
            else
              body_blocks[#body_blocks + 1] = child
            end
          end
          local parts = {
            h.make_directive(
              kind .. " " .. h.quote_lean_string(ctx.prefix_id(el.identifier)),
              ctx.render_blocks(body_blocks, false)
            ),
          }
          for _, proof in ipairs(nested_proofs) do
            parts[#parts + 1] = bind_proof(proof, el.identifier, ctx, super)
          end
          ctx.last_statement = #nested_proofs == 0 and el.identifier or nil
          return table.concat(parts, "\n\n")
        end

        -- Non-nested proof binding priority (VersoBlueprint requires statements to precede proofs):
        --   1. Explicit `of="<id>"` attribute (optional leading `#` stripped)
        --   2. First `#fragment` link to a preceding statement inside the proof's title
        --   3. Immediately preceding unproved statement (`ctx.last_statement`)
        if is_proof(el) then
          local target
          local explicit_of = el.attributes["of"]
          if explicit_of and explicit_of ~= "" then
            target = explicit_of:gsub("^#", "")
            if not ctx.seen_statements[target] then
              if ctx.statements[target] ~= nil then
                pandoc.log.warn("proof 'of' target '" .. target .. "' appears later in the document; keeping as div")
              else
                pandoc.log.warn("proof 'of' target '" .. target .. "' not found in document; keeping as div")
              end
              ctx.last_statement = nil
              return super(el)
            end
          else
            target = proof_title_target(el, ctx.seen_statements) or ctx.last_statement
          end
          ctx.last_statement = nil
          if target then
            return bind_proof(el, target, ctx, super)
          end
          pandoc.log.warn("detached proof has no immediately preceding unproved statement; keeping as div")
          return super(el)
        end

        return super(el)
      end,
    },
  })
end

function Template()
  return "$body$"
end

Writer = M.make_writer()

return M
