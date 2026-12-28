--- Atelier - Typst Notes Filter
--- @module "atelier-typst-notes"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Mark the blocks that margin notes sit beside in Typst.
--- @description A Typst page has no note column, so a margin note sits
--- beside the block that holds it or follows it. The filter runs at `pre-ast`,
--- where the document is plain Pandoc and a figure still shows its
--- attributes. It writes no Typst: it wraps blocks in plain divs, which
--- `atelier-typst-margins.lua` turns into calls of `typst/local-layout.typ`
--- after Quarto has written its `note` calls.
---
--- - `.atelier-beside`: a paragraph and its notes, with the block margin
---   content before it in a first `.atelier-beside-note` div.
--- - `.atelier-margin-block`: block margin content with no paragraph after it.
--- - `.atelier-notes-flush`: after a block whose inside the filter does not
---   change, such as a table, so its inline notes show after it.
---
--- An inline note is a `.column-margin` or `.aside` span, a footnote under
--- `reference-location: margin`, or a citation under
--- `citation-location: margin`.
---
--- A document that sets `margin-geometry` keeps Quarto's note column instead.
--- The filter copies the keys that the user gave to `atelier-note-column`, so
--- that `atelier-typst-margins.lua` can tell them from the keys that Quarto
--- computes, and it marks nothing, the caption keys included.
--- Remove when: never. The local layout is Atelier design.

local MARGIN_CLASSES = { 'column-margin', 'aside' }
local CAPTION_KEYS = { 'cap-location', 'fig-cap-location', 'tbl-cap-location' }

--- The identifier prefixes of Quarto's cross-reference types: floats,
--- callouts, theorems, proofs, equations and sections. `crossref.custom`
--- adds the keys of the custom types of a document.
local CROSSREF_PREFIXES = {
  'fig', 'tbl', 'lst', 'nte', 'wrn', 'cau', 'tip', 'imp', 'prf', 'rem', 'sol',
  'thm', 'lem', 'cor', 'prp', 'cnj', 'def', 'exm', 'exr', 'alg', 'eq', 'sec',
}

--- @type table<string, boolean>
local crossref_prefixes = {}

--- @type { references: boolean, citations: boolean }
local margin = { references = false, citations = false }

--- @param class string
--- @param blocks pandoc.Blocks|pandoc.Block[]
--- @return pandoc.Div
local function mark(class, blocks)
  return pandoc.Div(blocks, pandoc.Attr('', { class }))
end

--- @param el pandoc.Div|pandoc.Span|pandoc.Image
--- @return boolean
local function in_margin(el)
  for _, class in ipairs(MARGIN_CLASSES) do
    if el.classes:includes(class) then
      return true
    end
  end
  return false
end

--- Answer the image of a block that is an image alone, as a paragraph or a
--- figure, or nil.
--- @param block pandoc.Block
--- @return pandoc.Image|nil
local function lone_image(block)
  if block.t == 'Para' then
    if #block.content == 1 and block.content[1].t == 'Image' then
      return block.content[1]
    end
    return nil
  end
  if block.t == 'Figure' then
    local found = nil
    block:walk({
      Image = function(image)
        found = found or image
      end,
    })
    return found
  end
  return nil
end

--- A margin block is a margin div, or a lone image that has a margin class.
--- @param block pandoc.Block|nil
--- @return boolean
local function margin_block(block)
  if block == nil then
    return false
  end
  if block.t == 'Div' then
    return in_margin(block)
  end
  local image = lone_image(block)
  return image ~= nil and in_margin(image)
end

--- Whether an identifier names a cross-reference target.
--- @param identifier string
--- @return boolean
local function is_crossref(identifier)
  local prefix = identifier:match('^(%a+)%-')
  return prefix ~= nil and crossref_prefixes[prefix] == true
end

--- Whether a citation is a citation and not a cross-reference, which is a
--- `Cite` too at `pre-ast`.
--- @param cite pandoc.Cite
--- @return boolean
local function cites_a_source(cite)
  for _, citation in ipairs(cite.citations) do
    if not is_crossref(citation.id) then
      return true
    end
  end
  return false
end

--- Whether a block holds an inline note. The body of a footnote is not read:
--- a note in it shows in the footnote.
--- @param block pandoc.Block
--- @return boolean
local function holds_inline_note(block)
  local found = false
  local bare = block:walk({
    Note = function()
      found = found or margin.references
      return {}
    end,
  })
  bare:walk({
    Span = function(span)
      found = found or in_margin(span)
    end,
    Cite = function(cite)
      found = found or (margin.citations and cites_a_source(cite))
    end,
  })
  return found
end

--- Whether the filter keeps the inside of a div as it is: a cross-reference
--- target, such as a float, whose caption must stay its caption.
--- @param div pandoc.Div
--- @return boolean
local function is_float(div)
  return is_crossref(div.identifier)
end

--- Remove the margin value of a caption location key from the attributes of an
--- element.
--- @param el pandoc.Div|pandoc.Image
--- @return boolean found
local function strip_caption_location(el)
  local found = false
  for _, key in ipairs(CAPTION_KEYS) do
    if el.attributes[key] == 'margin' then
      el.attributes[key] = nil
      found = true
    end
  end
  return found
end

--- Answer a float whose caption goes beside it, with the margin value removed,
--- or nil when the block has none.
--- @param block pandoc.Block
--- @return pandoc.Block|nil
local function caption_beside(block)
  local found = false
  if block.t == 'Div' then
    found = strip_caption_location(block)
  elseif block.t == 'Para' or block.t == 'Figure' then
    block = block:walk({
      Image = function(image)
        found = strip_caption_location(image) or found
        return image
      end,
    })
  end
  if found then
    return block
  end
  return nil
end

local place

--- @param items pandoc.List<pandoc.Blocks>
--- @return pandoc.List<pandoc.Blocks>
local function place_items(items)
  for index, item in ipairs(items) do
    items[index] = place(item)
  end
  return items
end

--- Move the margin spans of a heading, and its footnotes under margin
--- references, out of the heading, so that they show once, under it.
--- @param header pandoc.Header
--- @return pandoc.Header, pandoc.Blocks
local function heading_notes(header)
  local moved = pandoc.Blocks({})
  header = header:walk({
    Span = function(span)
      if in_margin(span) then
        moved:insert(pandoc.Para(span.content))
        return {}
      end
    end,
    Note = function(note)
      if margin.references then
        moved:extend(note.content)
        return {}
      end
    end,
  })
  return header, moved
end

--- Answer a block with the marks inside it, and whether its inline notes
--- need a flush mark after it.
--- @param block pandoc.Block
--- @return pandoc.Block, boolean
local function place_inside(block)
  if block.t == 'Div' and not is_float(block) or block.t == 'BlockQuote' then
    block.content = place(block.content)
    return block, false
  end
  if block.t == 'BulletList' or block.t == 'OrderedList' then
    block.content = place_items(block.content)
    return block, false
  end
  if block.t == 'DefinitionList' then
    local flush = false
    for _, item in ipairs(block.content) do
      flush = flush or holds_inline_note(pandoc.Plain(item[1]))
      item[2] = place_items(item[2])
    end
    return block, flush
  end
  return block, holds_inline_note(block)
end

--- @param blocks pandoc.Blocks
--- @return pandoc.Blocks
place = function(blocks)
  local out = pandoc.Blocks({})
  local index = 1
  while index <= #blocks do
    local block = blocks[index]
    local is_margin = margin_block(block)
    local captioned = not is_margin and caption_beside(block) or nil
    if is_margin then
      local run = pandoc.Blocks({ block })
      while margin_block(blocks[index + 1]) do
        index = index + 1
        run:insert(blocks[index])
      end
      local following = blocks[index + 1]
      if following ~= nil and following.t == 'Para' and lone_image(following) == nil then
        out:insert(mark('atelier-beside', { mark('atelier-beside-note', run), following }))
        index = index + 1
      else
        out:insert(mark('atelier-margin-block', run))
      end
    elseif captioned ~= nil then
      out:insert(mark('atelier-caption-beside', { captioned }))
    elseif (block.t == 'Para' or block.t == 'Plain') and lone_image(block) == nil and holds_inline_note(block) then
      out:insert(mark('atelier-beside', { block }))
    elseif block.t == 'Header' then
      local header, moved = heading_notes(block)
      out:insert(header)
      if #moved > 0 then
        out:insert(mark('atelier-margin-block', moved))
      end
      if holds_inline_note(header) then
        out:insert(mark('atelier-notes-flush', {}))
      end
    else
      local placed, flush = place_inside(block)
      out:insert(placed)
      if flush then
        out:insert(mark('atelier-notes-flush', {}))
      end
    end
    index = index + 1
  end
  return out
end

--- Read the location options that Quarto does not give filters.
-- Quarto has no Lua API for `reference-location` and `citation-location`, so
-- this reads them from Quarto's internal `param`, as `palette.lua` does for
-- the brand. Without `param`, margin references and citations are not
-- marked, and show as an aside at the end of the document.
-- Upstream: https://github.com/quarto-dev/quarto-cli/issues/15559
-- Remove when: the minimum Quarto version includes the fix.
local function read_locations()
  if type(_G.param) ~= 'function' then
    return
  end
  margin.references = _G.param('reference-location', 'document') == 'margin'
  margin.citations = _G.param('citation-location', 'document') == 'margin'
end

--- Answer the geometry keys that the user gave as plain strings.
--- @param geometry pandoc.MetaValue
--- @return table
local function given_geometry(geometry)
  local given = {}
  if type(geometry) ~= 'table' then
    return given
  end
  for _, side in ipairs({ 'inner', 'outer' }) do
    if type(geometry[side]) == 'table' then
      given[side] = {}
      for key, value in pairs(geometry[side]) do
        given[side][key] = pandoc.utils.stringify(value)
      end
    end
  end
  if geometry.clearance ~= nil then
    given.clearance = pandoc.utils.stringify(geometry.clearance)
  end
  return given
end

--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc
local function mark_notes(doc)
  if doc.meta['margin-geometry'] ~= nil then
    doc.meta['atelier-note-column'] = pandoc.MetaMap(given_geometry(doc.meta['margin-geometry']))
    return doc
  end
  read_locations()
  for _, prefix in ipairs(CROSSREF_PREFIXES) do
    crossref_prefixes[prefix] = true
  end
  local crossref = doc.meta.crossref
  if type(crossref) == 'table' and type(crossref.custom) == 'table' then
    for _, custom in ipairs(crossref.custom) do
      if type(custom) == 'table' and custom.key ~= nil then
        crossref_prefixes[pandoc.utils.stringify(custom.key)] = true
      end
    end
  end
  if margin.references then
    doc.meta['atelier-margin-references'] = true
  end
  for _, key in ipairs(CAPTION_KEYS) do
    if doc.meta[key] ~= nil and pandoc.utils.stringify(doc.meta[key]) == 'margin' then
      doc.meta[key] = nil
      doc.meta['atelier-margin-captions'] = true
    end
  end
  doc.blocks = place(doc.blocks)
  return doc
end

return {
  { Pandoc = mark_notes },
}
