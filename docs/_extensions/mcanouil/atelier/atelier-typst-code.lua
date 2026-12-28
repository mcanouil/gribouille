--- Atelier - Typst Inline Code Filter
--- @module "atelier-typst-code"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Write inline code with the Atelier code colours in Typst.
--- @description The filter runs after Quarto and after preview-colour, so it
--- sees the code that shortcodes such as `kbd` return and the code that
--- preview-colour has marked with a swatch. Inline code with no language gets
--- the Atelier chip; code with a language keeps its highlighting in the same
--- box.
--- Remove when: never. The chip is Atelier design.

local atelier = require(quarto.utils.resolve_path('kit.lua'):gsub('%.lua$', ''))
local loader = atelier.loader
local escape = loader.common('escape')
local terminal = loader.common('terminal')
local typst_string = escape.typst_string

--- Write inline code with the Atelier code colours. Code with a language
--- that Pandoc highlights keeps that highlighting, in the same box.
--- @param code pandoc.Code
--- @return pandoc.RawInline|pandoc.Inlines
local function inline_code(code)
  if terminal.highlighted(code) then
    return pandoc.Inlines({ pandoc.RawInline('typst', '#atelier-inline-box['), code, pandoc.RawInline('typst', ']') })
  end
  return pandoc.RawInline('typst', '#atelier-inline-code(' .. typst_string(code.text) .. ')')
end

return {
  { Code = inline_code },
}
