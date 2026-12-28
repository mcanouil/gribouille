--- Atelier - Appendix numbering of a Typst book
--- @module "atelier-typst-appendices"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Number the appendices of a Typst book with letters, as its HTML pages do.
--- @description The rule is in `_vendor/quarto-kit/chapters.lua`.
--- It runs before the bundled typst-extras filter, which restores the heading
--- counter when a supplementary part ends.

local atelier = require(quarto.utils.resolve_path('kit.lua'):gsub('%.lua$', ''))
local chapters = atelier.loader.common('chapters')

if not quarto.doc.is_format('typst') then
  return {}
end

--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc|nil
local function number_appendices(doc)
  local blocks = chapters.number_appendices(doc.blocks)
  if blocks == nil then
    return nil
  end
  doc.blocks = blocks
  return doc
end

return { { Pandoc = atelier.ctx.guard(number_appendices) } }
