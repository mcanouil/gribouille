--- Typst Extras - Filter
--- @module "typst-extras"
--- @license MIT License
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Entry filter of typst-extras.
--- @description Reads the `typst-extras` options and runs each module on Typst output.
---   With no option and no markup, the document is left unchanged.

local options_module = require(quarto.utils.resolve_path('_modules/options.lua'):gsub('%.lua$', ''))
local schema = require(quarto.utils.resolve_path('_vendor/quarto-wizard/schema.lua'):gsub('%.lua$', ''))
local check = require(quarto.utils.resolve_path('_vendor/quarto-lua-modules/schema-check.lua'):gsub('%.lua$', ''))

--- The schema check, built once and used for every document.
--- A schema that cannot be read is reported and the render carries on.
local checker = check.new(schema, 'typst-extras')

--- Modules to run, in order.
--- @type table[]
local modules = {
  require(quarto.utils.resolve_path('_modules/sections.lua'):gsub('%.lua$', '')),
  require(quarto.utils.resolve_path('_modules/list-of.lua'):gsub('%.lua$', '')),
  require(quarto.utils.resolve_path('_modules/math-alt.lua'):gsub('%.lua$', '')),
  require(quarto.utils.resolve_path('_modules/fig-alt.lua'):gsub('%.lua$', '')),
  require(quarto.utils.resolve_path('_modules/watermark.lua'):gsub('%.lua$', '')),
}

--- Options read from the document metadata.
--- @type table
local options = {}

--- Read the options from the document metadata.
--- @param meta pandoc.Meta
--- @return pandoc.Meta
local function read_options(meta)
  options = options_module.read(meta)
  return meta
end

--- Check the attributes of a Div or Span against the schema.
--- This runs before any module changes the element, so each element is checked once.
--- @param el pandoc.Div|pandoc.Span
local function check_element(el)
  checker:element(el)
end

--- Run the modules on the document.
--- Modules that set `all_formats` also run outside Typst output.
--- The Typst check sits here so that it runs per render, not at load time.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc
local function process_document(doc)
  local is_typst = quarto.doc.is_format('typst')
  for _, module in ipairs(modules) do
    if is_typst or module.all_formats then
      doc = module.apply(doc, options)
    end
  end
  return doc
end

return check.guard(checker, {
  { Meta = read_options },
  { Div = check_element, Span = check_element },
  { Pandoc = process_document }
})
