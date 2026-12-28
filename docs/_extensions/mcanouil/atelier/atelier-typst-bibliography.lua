--- Atelier - Typst Bibliography Filter
--- @module "atelier-typst-bibliography"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Place the Typst bibliography, or leave it out.
--- @description A document with a bibliography and no citation, counting
--- `nocite` and the citations of workshop answers, gets no bibliography. A
--- document with a `#refs` div gets the bibliography in that div, under the
--- heading of the author, and the heading starts back matter, with no
--- divider. With no `#refs` div, the bibliography stays where Quarto puts it.

local atelier = require(quarto.utils.resolve_path('kit.lua'):gsub('%.lua$', ''))

--- Mark the level-1 heading just before a top-level `#refs` div as back matter.
--- @param blocks pandoc.Blocks
local function mark_back_matter(blocks)
  for index, block in ipairs(blocks) do
    if block.t == 'Div' and block.identifier == 'refs' then
      local heading = index - 1
      while heading > 0 and blocks[heading].t == 'RawBlock' do
        heading = heading - 1
      end
      if heading > 0 and blocks[heading].t == 'Header' and blocks[heading].level == 1 then
        blocks:insert(heading, pandoc.RawBlock('typst', '#kit-back-matter-next.update(true)'))
      end
      return
    end
  end
end

--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc|nil
local function bibliography(doc)
  if doc.meta.bibliography == nil or doc.meta['suppress-bibliography'] then
    return nil
  end
  doc = atelier.loader.common('bibliography').place(doc, {})
  if doc.meta.bibliography == nil then
    local blocks = doc.blocks
    mark_back_matter(blocks)
    doc.blocks = blocks
  end
  return doc
end

return {
  { Pandoc = bibliography },
}
