--- @module "schema-filter"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
---
--- Checks the document configuration under `revealjs-codefrag`, and the
--- attributes of each code block, against the extension schema. The rest of
--- the extension is a Reveal.js plugin that runs in the browser, so this is the
--- only place a fault in the configuration is seen while the document is built.

--- Extension name constant
local EXTENSION_NAME = 'codefrag'

--- Load modules
local schema = require(quarto.utils.resolve_path('_vendor/quarto-wizard/schema.lua'):gsub('%.lua$', ''))
local check = require(quarto.utils.resolve_path('_vendor/quarto-lua-modules/schema-check.lua'):gsub('%.lua$', ''))

--- The schema check, built once and used once per document. It reads
--- `_schema.yml` on the way in, and checks the document configuration once.
---
--- The validator is injected rather than required by the check module, so the
--- two vendored sources stay independent of where the other was placed.
---
--- The extension contributes a Reveal.js plugin and no shortcode, so there is
--- no call to check. It runs from the `Meta` handler of the guard and a
--- `CodeBlock` handler, and both leave the document unchanged.
---
--- A schema that cannot be read is reported by the module as an error and the
--- render carries on: a configuration file must not stop a document.
local checker = check.new(schema, EXTENSION_NAME)

--- Check the attributes of a code block against the `CodeBlock` group of the
--- extension schema. The block is returned unchanged: this pass reports only.
--- @param el pandoc.CodeBlock The code block
local function check_code_block(el)
  checker:element(el)
end

--- Module export table.
--- The guard checks the `revealjs-codefrag` block, which the schema names as
--- its `optionsKey`, from a `Meta` pass of its own. The code block check then
--- runs only when the document leaves `enabled` on.
--- @type table
return check.guard(checker, {
  { CodeBlock = check_code_block }
})
