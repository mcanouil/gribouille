--- Atelier - Typst Margins Filter
--- @module "atelier-typst-margins"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Lay out the margin content of a Typst page.
--- @description Margin content makes Quarto write `margin-geometry`, and the
--- Typst template then lays every page out with a note column. Atelier keeps
--- the text width and shows each note beside its block instead, so this
--- filter deletes `margin-geometry`, after it copies the note width and gap
--- to `atelier-note`. It also turns the marks of `atelier-typst-notes.lua`
--- into the calls of `typst/local-layout.typ`. It runs at `post-render`,
--- after the layout filters of Quarto, which write `margin-geometry` and the
--- `note` calls. A document that keeps Quarto's note column, which the
--- `atelier-note-column` metadata marks, keeps its `margin-geometry`; for it,
--- this filter completes the geometry, writes the margins back and writes
--- `atelier-frame`, the left and right margins, for the header and the footer.

local DEFAULT_SIDE = '20mm'

--- @param text string
--- @return pandoc.RawBlock
local function raw(text)
  return pandoc.RawBlock('typst', text)
end

--- Answer blocks inside a Typst content argument that `opening` starts.
--- @param opening string
--- @param blocks pandoc.Blocks
--- @return pandoc.Blocks
local function call(opening, blocks)
  local out = pandoc.Blocks({ raw(opening) })
  out:extend(blocks)
  out:insert(raw(']'))
  return out
end

--- @param meta pandoc.Meta
--- @return pandoc.Meta
local function write_frame(meta)
  if meta['margin-geometry'] == nil then
    return meta
  end
  local margin = type(meta.margin) == 'table' and meta.margin or {}
  meta['atelier-frame'] = pandoc.MetaMap({
    left = pandoc.utils.stringify(margin.left or margin.x or DEFAULT_SIDE),
    right = pandoc.utils.stringify(margin.right or margin.x or DEFAULT_SIDE),
  })
  return meta
end

--- @param value pandoc.MetaValue|nil
--- @param default string
--- @return string
local function text(value, default)
  if value == nil then
    return default
  end
  return pandoc.utils.stringify(value)
end

-- With the note column, Quarto ignores `margin.y`, gives a one-sided page an
-- inner column, and leaves a partial `margin-geometry` that does not compile.
-- This writes every key of the geometry: a key that the user gave, which
-- `atelier-note-column` holds, wins, and the others come from the margins.
-- Upstream: https://github.com/quarto-dev/quarto-cli/issues/15400 (margin.y ignored)
-- Upstream: https://github.com/quarto-dev/quarto-cli/issues/14573 (margin.x mapped to the inner column)
-- Upstream: https://github.com/quarto-dev/quarto-cli/issues/15558 (partial margin-geometry)
-- Remove when: the minimum Quarto version includes all three fixes.

--- @param meta pandoc.Meta
--- @return pandoc.Meta
local function keep_margins(meta)
  local geometry = meta['margin-geometry']
  if geometry == nil then
    return meta
  end
  local margin = type(meta.margin) == 'table' and meta.margin or {}
  local given = type(meta['atelier-note-column']) == 'table' and meta['atelier-note-column'] or {}
  local inner = type(given.inner) == 'table' and given.inner or {}
  local outer = type(given.outer) == 'table' and given.outer or {}
  geometry.inner = {
    far = text(inner.far, text(margin.left or margin.x, DEFAULT_SIDE)),
    width = text(inner.width, '0pt'),
    separation = text(inner.separation, '0pt'),
  }
  geometry.outer = {
    far = text(outer.far, text(margin.right or margin.x, DEFAULT_SIDE)),
    width = text(outer.width, '40mm'),
    separation = text(outer.separation, '8mm'),
  }
  geometry.clearance = text(given.clearance, '12pt')
  margin.top = margin.top or margin.y
  margin.bottom = margin.bottom or margin.y
  meta.margin = margin
  return meta
end

--- Answer a mark as the Typst call that it stands for.
--- @param div pandoc.Div
--- @return pandoc.Blocks|nil
local function render_mark(div)
  local classes = div.classes
  if classes:includes('atelier-notes-flush') then
    return pandoc.Blocks({ raw('#atelier-notes-flush()') })
  end
  if classes:includes('atelier-caption-beside') then
    return call('#atelier-caption-beside[', div.content)
  end
  if classes:includes('atelier-margin-block') then
    return call('#atelier-margin-block[', div.content)
  end
  if not classes:includes('atelier-beside') then
    return nil
  end
  local first = div.content[1]
  if first ~= nil and first.t == 'Div' and first.classes:includes('atelier-beside-note') then
    local out = pandoc.Blocks({ raw('#atelier-beside(note: [') })
    out:extend(first.content)
    out:insert(raw('])['))
    for index = 2, #div.content do
      out:insert(div.content[index])
    end
    out:insert(raw(']'))
    return out
  end
  return call('#atelier-beside[', div.content)
end

--- Copy the note width and gap of `margin-geometry` to `atelier-note`, and
--- delete `margin-geometry`, unless `atelier-note-column` marks a document
--- that keeps the note column.
--- @param meta pandoc.Meta
--- @return pandoc.Meta
local function drop_geometry(meta)
  local geometry = meta['margin-geometry']
  if geometry == nil or meta['atelier-note-column'] then
    return meta
  end
  if type(geometry.outer) == 'table' then
    meta['atelier-note'] = pandoc.MetaMap({
      width = geometry.outer.width,
      gap = geometry.outer.separation,
    })
  end
  meta['margin-geometry'] = nil
  return meta
end

return {
  { Div = render_mark },
  { Meta = drop_geometry },
  { Meta = write_frame },
  { Meta = keep_margins },
}
