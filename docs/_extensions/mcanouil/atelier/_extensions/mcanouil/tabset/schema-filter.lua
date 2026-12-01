--- @module "schema-filter"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
---
--- Checks the attributes of each `Div` and each slide heading against the
--- extension schema. The rest of the extension is a Reveal.js plugin that runs
--- in the browser, so this is the only place a fault is seen while the
--- document is built.

--- Extension name constant
local EXTENSION_NAME = 'tabset'

--- Load modules
local schema = require(quarto.utils.resolve_path('_vendor/quarto-wizard/schema.lua'):gsub('%.lua$', ''))
local check = require(quarto.utils.resolve_path('_vendor/quarto-lua-modules/schema-check.lua'):gsub('%.lua$', ''))

--- The schema check, built once and used once per document.
--- A schema that cannot be read is reported by the module as an error and the
--- render carries on: a configuration file must not stop a document.
local checker = check.new(schema, EXTENSION_NAME)

--- Check the document configuration against the extension schema.
--- @param meta pandoc.Meta The document metadata
--- @return pandoc.Meta The metadata, unchanged
local function check_options(meta)
  checker:options(meta)
  return meta
end

--- Check the attributes of an element against the group of each of its classes.
--- The element is returned unchanged: this pass reports only.
--- @param el pandoc.Div|pandoc.Header The element
--- @return nil
local function check_element(el)
  checker:element(el)
end

--- Module export table.
--- The filter runs at `pre-ast` in `_extension.yml`: Quarto 1 turns a
--- `.panel-tabset` Div into a custom node before the default position, so a
--- `Div` handler placed there never sees it.
--- @type table
return {
  { Meta = check_options, Div = check_element, Header = check_element }
}
