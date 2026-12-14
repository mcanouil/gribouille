--- Atelier - Document Filter
--- @module "atelier-document"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Check the Atelier options, and give HTML and Reveal.js the document model.
--- @description Checks the options under `extensions.atelier` against
--- `_schema.yml` at each render, with the vendored `schema-check.lua`, and
--- warns about an unknown key or a wrong type.
--- `atelier-html-parts.lua` writes the HTML title block, and
--- `atelier-revealjs.lua` the title slide.
--- After the blocks, an HTML page gets its closing and its end matter
--- (funding, then the CRediT table), and a deck gets the end matter slides
--- and the closing slide last. `workshop/typst.lua` writes the Typst closing
--- and end matter.

local atelier = require(quarto.utils.resolve_path('kit.lua'):gsub('%.lua$', ''))
local site = require(quarto.utils.resolve_path('logo.lua'):gsub('%.lua$', ''))
local schema = require(quarto.utils.resolve_path('_vendor/quarto-wizard/schema.lua'):gsub('%.lua$', ''))

local ctx = atelier.ctx
local loader = atelier.loader
local check = loader.vendor('schema-check')
local authors = loader.common('authors')
local closing = loader.common('closing')
local end_matter = loader.common('end-matter')

--- @type table The options check, built once for the render.
local checker = check.new(schema, 'atelier')

--- The prefixes of Quarto cross-reference identifiers. A citation with
--- another identifier cites the bibliography.
--- @type table<string, boolean>
local CROSSREF = {
  fig = true, tbl = true, lst = true, sec = true, eq = true, thm = true, lem = true,
  cor = true, prp = true, cnj = true, def = true, exm = true, exr = true, sol = true,
  rem = true, nte = true, tip = true, wrn = true, imp = true, cau = true,
}

--- The plain text of a metadata value, or an empty string.
--- @param value any
--- @return string
local function text_of(value)
  if value == nil then
    return ''
  end
  return pandoc.utils.stringify(value)
end

local in_book = atelier.in_book

--- Answer which of the copyright and the licence Quarto shows in its HTML
--- appendix, as Copyright and Reuse. Quarto shows no appendix in a book or
--- with `appendix-style` `none` or `false`. It shows the copyright only as a
--- string or a `statement`, and the licence only as a string, a list or a
--- `text`.
--- @param meta table The document metadata
--- @return { copyright: boolean, licence: boolean }
local function appendix_rights(meta)
  local style = meta['appendix-style']
  if style == false or text_of(style) == 'none' or text_of(style) == 'false' or in_book(meta) then
    return { copyright = false, licence = false }
  end
  local function shown(value, key)
    if pandoc.utils.type(value) == 'table' then
      value = value[key]
    end
    return text_of(value) ~= ''
  end
  return {
    copyright = shown(meta.copyright, 'statement'),
    licence = shown(meta.license, 'text'),
  }
end

--- Finish an HTML page: the closing at the end of the body, then the funding
--- and the CRediT table as `.appendix` sections, which Quarto moves into its
--- appendix. The closing drops its copyright and its licence line when
--- Quarto's appendix shows it. The pages of a website or a book share their
--- authors and their funding, so such a page shows the end matter only when
--- it sets `extensions.atelier.closing`.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc|nil
local function finish_html(doc)
  local list = authors.collect(doc.meta, ctx)
  local model = atelier.closing(doc.meta, { authors = list, shown = appendix_rights(doc.meta) })
  local matter = pandoc.Blocks({})
  if model ~= nil or not (site.in_website() or in_book(doc.meta)) then
    matter = end_matter.blocks(doc.meta, 'html', { authors = list }, ctx)
  end
  if model == nil and #matter == 0 then
    return nil
  end
  if model ~= nil then
    doc.blocks:insert(closing.html(model))
  end
  doc.blocks = end_matter.place(doc.blocks, matter)
  return doc
end

--- Tell whether a deck cites the bibliography, and whether it has a `#refs`
--- div of its own.
--- @param doc pandoc.Pandoc
--- @return boolean cites
--- @return boolean refs
local function references(doc)
  local cites, refs = false, false
  if doc.meta.bibliography == nil and doc.meta.references == nil then
    return cites, refs
  end
  doc:walk({
    Cite = function(cite)
      for _, citation in ipairs(cite.citations) do
        if not CROSSREF[citation.id:match('^(%a+)%-') or ''] then
          cites = true
        end
      end
    end,
    Div = function(div)
      if div.identifier == 'refs' then
        refs = true
      end
    end,
  })
  return cites, refs
end

--- Finish a deck: a references slide when the deck cites the bibliography
--- and has no `#refs` div, then one slide for each part of the end matter
--- (funding, CRediT table, citation), then the closing slide, so the
--- closing is the last slide. The footer of every slide shows the
--- copyright and the licence, so the closing slide leaves them out. A deck
--- with no closing and no end matter gets no slide from Atelier.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc|nil
local function finish_deck(doc)
  local list = authors.collect(doc.meta, ctx)
  local model = atelier.closing(doc.meta, { authors = list, shown = { copyright = true, licence = true } })
  local matter = end_matter.blocks(doc.meta, 'revealjs', { authors = list }, ctx)
  if model == nil and #matter == 0 then
    return nil
  end
  local cites, refs = references(doc)
  if cites and not refs then
    doc.blocks:insert(pandoc.Header(2, pandoc.Inlines(ctx.label('section-title-references')),
      pandoc.Attr('atelier-references', { 'unnumbered' })))
    doc.blocks:insert(pandoc.Div({}, pandoc.Attr('refs')))
  end
  doc.blocks = end_matter.place(doc.blocks, matter)
  if model ~= nil then
    doc.blocks:extend(closing.deck(model))
  end
  return doc
end

--- Add the closing and the end matter of an HTML page or a deck.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc|nil
local function write_body(doc)
  local kind = atelier.output_format()
  if kind == 'html' then
    return finish_html(doc)
  elseif kind == 'revealjs' then
    return finish_deck(doc)
  end
  return nil
end

return check.guard(checker, {
  { Pandoc = ctx.guard(write_body) },
})
