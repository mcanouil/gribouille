--- @module "bibliography"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Place of the bibliography in a Typst document
--- @description Puts the Typst bibliography in the `#refs` division of the
--- document, and leaves it out of a document that cites nothing.

local loader = dofile((debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './') .. 'loader.lua')
local context = loader.common('context')
local escape = loader.common('escape')

local M = {}

--- Answer the text of a metadata value, with the text of raw inlines kept:
--- Quarto passes paths to Typst as raw Typst inlines.
--- @param value any
--- @return string
local function raw_text(value)
  if pandoc.utils.type(value) == 'Inlines' then
    value = value:walk({ RawInline = function(raw) return pandoc.Str(raw.text) end })
  end
  return pandoc.utils.stringify(value)
end

--- Answer the Typst call of the bibliography. The style is a string, because
--- Quarto escapes the path of a CSL file as markup.
--- Upstream: https://github.com/quarto-dev/quarto-cli/issues/11552
--- Remove when: the minimum Quarto version includes the fix.
--- @param meta pandoc.Meta
--- @param title string|nil
--- @return string
local function call(meta, title)
  local files = meta.bibliography
  if pandoc.utils.type(files) ~= 'List' then
    files = { files }
  end
  local paths = {}
  for _, file in ipairs(files) do
    paths[#paths + 1] = escape.typst_string(raw_text(file))
  end
  local style = meta.csl or meta.bibliographystyle
  return '#bibliography((' .. table.concat(paths, ', ') .. ',), title: ' .. escape.typst_literal(title)
    .. (style ~= nil and (', style: ' .. escape.typst_string(raw_text(style))) or '') .. ')'
end

--- Answer whether a document cites a source, in its blocks or in its
--- metadata, such as `nocite`.
--- @param doc pandoc.Pandoc
--- @return boolean
local function cites(doc)
  local found = false
  doc:walk({ Cite = function() found = true end })
  return found
end

--- Put the bibliography of a Typst document in its first `#refs` division, at
--- any depth, and clear the `bibliography` metadata so that the template of
--- Quarto does not write it a second time: with `suppress-bibliography`, the
--- template hides the second one but still writes it. A document that cites
--- nothing gets no bibliography, because Typst would write its heading alone.
--- A document with no `#refs` division stays as it is, and Quarto writes its
--- bibliography.
--- Upstream: https://github.com/quarto-dev/quarto-cli/issues/8710
--- Remove when: the minimum Quarto version includes the fix.
--- @param doc pandoc.Pandoc
--- @param settings { title: string|nil } `title`: title that Typst writes above the entries; none by default, because the document has its own heading
--- @return pandoc.Pandoc
function M.place(doc, settings)
  local meta = doc.meta
  if meta.bibliography == nil or context.text(meta['suppress-bibliography']) == 'true' then
    return doc
  end
  local placed = not cites(doc)
  if not placed then
    doc.blocks = doc.blocks:walk({
      Div = function(div)
        if div.identifier == 'refs' and not placed then
          placed = true
          div.content = pandoc.Blocks({ pandoc.RawBlock('typst', call(meta, settings.title)) })
          return div
        end
      end,
    })
  end
  if placed then
    meta.bibliography = nil
    doc.meta = meta
  end
  return doc
end

return M
