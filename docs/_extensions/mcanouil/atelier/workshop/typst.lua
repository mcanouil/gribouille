--- Atelier - Workshop Typst Writer
--- @module "workshop/typst"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Write the workshop data and the end matter of a Typst handout.
--- @description In workshop mode, the title block gets the workshop labels
--- and the session duration. After the blocks, the handout gets the closing
--- section and the end matter of the common `end-matter.lua`: the funding,
--- the CRediT table of `kit-credit-table`, and the citation, which the
--- template shows with `kit-citation-section` after the bibliography.

local atelier = require(quarto.utils.resolve_path('kit.lua'):gsub('%.lua$', ''))
local ctx = atelier.ctx
local core = require(quarto.utils.resolve_path('workshop/core.lua'):gsub('%.lua$', ''))
local authors = atelier.loader.common('authors')
local end_matter = atelier.loader.common('end-matter')
local closing_mod = atelier.loader.common('closing')
local chapters = atelier.loader.common('chapters')
local workshop = atelier.loader.common('workshop')
local escape = atelier.loader.common('escape')

local M = {}

--- Set the workshop labels and the duration of a workshop handout.
--- @param meta table The document metadata
--- @param model table The page model of `core.page`
--- @return table|nil The changed metadata of a workshop page, or nil
function M.publish(meta, model)
  if model.mode ~= core.MODE_WORKSHOP then
    return nil
  end
  core.apply_title_labels(meta, model.labels)
  if model.duration ~= nil then
    meta['atelier-duration'] = pandoc.MetaInlines(pandoc.Inlines(workshop.format_duration(model.duration, ctx)))
  end
  return meta
end

--- Mark the level-1 headings of blocks that go into a Typst content block,
--- for the chapter pass of `atelier-typst.lua`, which runs after this writer
--- has put the content in the list of its parent.
--- @param blocks pandoc.Blocks
--- @return pandoc.Blocks
function M.mark_nested(blocks)
  return pandoc.Blocks(blocks):walk({
    Header = function(header)
      if header.level == 1 then
        header.classes:insert(chapters.NESTED_CLASS)
        return header
      end
    end,
  })
end

--- Answer the end matter for the top level of the handout: the funding
--- part becomes an unnumbered level-1 heading of back matter and its
--- content, and the funding heading and the CRediT table each end their
--- chapter page, as a level-1 heading does.
--- @param matter pandoc.Blocks The blocks of `end_matter.blocks`
--- @return pandoc.Blocks
local function top_level(matter)
  local blocks = pandoc.Blocks({})
  for _, block in ipairs(matter) do
    if block.t == 'Div' and block.classes:includes('kit-funding') then
      local title = pandoc.utils.stringify(block.content[1])
      blocks:insert(pandoc.RawBlock('typst', '#kit-back-matter-next.update(true)'))
      blocks:insert(pandoc.RawBlock('typst', '#heading(level: 1, numbering: none, ' .. escape.typst_string(title) .. ')'))
      blocks:insert(pandoc.RawBlock('typst', '#kit-chapter-end()'))
      for position = 2, #block.content do
        blocks:insert(block.content[position])
      end
    else
      blocks:insert(block)
      if block.t == 'RawBlock' and block.text:find('^#kit%-credit%-table%(') then
        blocks:insert(pandoc.RawBlock('typst', '#kit-chapter-end()'))
      end
    end
  end
  return blocks
end

--- Finish the handout after its blocks: the closing section, then the
--- funding and the CRediT table. The bibliography follows, then the citation
--- from the template, and a closing page, if the report has one, comes last.
--- @param doc pandoc.Pandoc The document
--- @param model table The page model
--- @return pandoc.Pandoc
function M.finish(doc, model)
  local list = authors.collect(doc.meta, ctx)
  local closing = atelier.closing(doc.meta, { authors = list })
  if closing ~= nil then
    if closing.content ~= nil then
      closing.content = M.mark_nested(closing.content)
    end
    doc.blocks:extend(closing_mod.typst(closing, ctx))
    if model.options['closing-page'] ~= true then
      doc.blocks:insert(pandoc.RawBlock('typst', '#context kit-closing-section(kit-closing-data.get())'))
    end
  end
  doc.blocks:extend(top_level(end_matter.blocks(doc.meta, 'typst', { authors = list, citation_in_template = true }, ctx)))
  return doc
end

return M
