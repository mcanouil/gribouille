--- Atelier - Accessibility Filter
--- @module "atelier-a11y"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Wire the common accessibility files into Atelier.
--- @description Warns once for each figure or image with no alt text, with
--- the vendored `alt-text.lua`.
--- An HTML page gets the `#kit-labels` element, which
--- `common/html/a11y-document.html` reads.
--- A Typst document stops before Typst when it has no title, and its task
--- lists become `kit-task-list` calls whose boxes give their state as
--- alternative text, with `common/lua/typst-pdfua.lua`.

local atelier = require(quarto.utils.resolve_path('kit.lua'):gsub('%.lua$', ''))

local ctx = atelier.ctx
local typst_pdfua = atelier.loader.common('typst-pdfua')
local alt_text = atelier.loader.vendor('alt-text')

--- Write the labels element of an HTML page, or check the title of a Typst
--- document.
--- @param meta pandoc.Meta
--- @return nil
local function on_meta(meta)
  if quarto.doc.is_format('typst') then
    typst_pdfua.require_title(meta, ctx)
  elseif quarto.doc.is_format('html') and not quarto.doc.is_format('revealjs') then
    quarto.doc.include_text('in-header', atelier.json_script('kit-labels', atelier.labels()))
  end
  return nil
end

--- Rewrite the task lists of a Typst document.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc|nil
local function on_pandoc(doc)
  if not quarto.doc.is_format('typst') then
    return nil
  end
  doc.blocks = typst_pdfua.task_lists(doc.blocks, nil, ctx)
  return doc
end

return {
  alt_text.filter(ctx.name),
  { Meta = ctx.guard(on_meta), Pandoc = ctx.guard(on_pandoc) },
}
