-- Adjustable indents and right-aligned quote attributions, same marks as gordo and trufas:
--   ::: indent-4 / right-indent / right-indent-4      [text]{.inline-indent-4}
--   > The quote
--   >
--   > > Who said it
-- Only acts on these marks: a text without them comes out exactly as before.
local latex = FORMAT:match("latex") ~= nil
local html = FORMAT:match("html") ~= nil or FORMAT:match("epub") ~= nil

local function raw(s) return pandoc.RawBlock("latex", s) end

local function style(el, css)
  el.attributes.style = (el.attributes.style or "") .. css
  return el
end

local used = false

function Div(el)
  local left, right
  for _, class in ipairs(el.classes) do
    left = class:match("^indent%-(%d+)$") or left
    right = class:match("^right%-indent%-(%d+)$") or (class == "right-indent" and (right or "2")) or right
  end
  if not (left or right) then return nil end
  if right and not left and el.classes:includes("indent") then left = "2" end

  el = el:walk({ SoftBreak = function() return pandoc.LineBreak() end })
  left, right = (left or "0") .. "em", (right or "0") .. "em"
  if latex then
    used = true
    local blocks = el.content
    blocks:insert(1, raw("\\begin{adjustwidth}{" .. left .. "}{" .. right .. "}"))
    blocks:insert(raw("\\end{adjustwidth}"))
    return blocks
  elseif html then
    return style(el, "margin-left: " .. left .. "; margin-right: " .. right .. ";")
  end
  return el
end

function Span(el)
  for _, class in ipairs(el.classes) do
    local n = class:match("^inline%-indent%-(%d+)$")
    if n and latex then
      return { pandoc.RawInline("latex", "\\hspace*{" .. n .. "em}"), pandoc.Span(el.content) }
    elseif n and html then
      return style(el, "margin-left: " .. n .. "em;")
    end
  end
end

-- A quote of one paragraph inside another quote is its attribution
function BlockQuote(el)
  local found = false
  local out = pandoc.Blocks {}
  for _, b in ipairs(el.content) do
    if b.t == "BlockQuote" and #b.content == 1 and b.content[1].t == "Para" then
      found = true
      if latex then
        out:extend({ raw("\\begin{flushright}\\upshape"), b.content[1], raw("\\end{flushright}") })
      elseif html then
        out:insert(style(pandoc.Div(b.content), "text-align: right; font-style: normal;"))
      else
        out:insert(b)
      end
    else
      out:insert(b)
    end
  end
  if found then
    el.content = out
    return el
  end
end

-- The package is only loaded by the books that use it
function Pandoc(doc)
  if used then
    local h = doc.meta["header-includes"]
    if not h then h = pandoc.List {} elseif pandoc.utils.type(h) ~= "List" then h = pandoc.List { h } end
    h:insert(pandoc.MetaBlocks { raw("\\usepackage{changepage}") })
    doc.meta["header-includes"] = h
  end
  return doc
end
