--- Atelier - Palette Filter
--- @module "atelier-palette"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Give each format the common colour tokens of the document.
--- @description Resolves the `kit` colour tokens of both schemes with
--- `palette.lua`, and logs each brand or preset colour that was lifted to
--- reach its contrast goal. HTML and Reveal.js get the tokens as `--kit-*`
--- custom properties in the `kit-tokens` dependency; Typst gets them in the
--- `kit-tokens`, `kit-scheme` and `kit-preset` metadata, which
--- `_vendor/quarto-kit/tokens.typ` reads.

local palette = require(quarto.utils.resolve_path('palette.lua'):gsub('%.lua$', ''))
local atelier = require(quarto.utils.resolve_path('kit.lua'):gsub('%.lua$', ''))
local kit = atelier.loader.common('palette')
local ctx = atelier.ctx

--- The selector of the dark tokens of an HTML page. `html/theme.scss` maps
--- the Atelier tokens on `:root`, so the dark tokens must apply to `:root`
--- too, and Quarto marks the dark scheme on `body`.
--- @type string
local HTML_DARK = ':root:has(> body.quarto-dark)'

--- The selectors of a deck, as `atelier-revealjs.lua` scopes the Atelier
--- tokens. The frame around a dark slide takes the dark tokens too, so the
--- Atelier tokens that read a `kit` token get the dark value there.
--- @type { light: string, dark: string }
local DECK = {
  light = atelier.DECK_SCOPES.light,
  dark = atelier.DECK_SCOPES.dark_all,
}

--- Add the tokens as the `kit-tokens` dependency.
--- @param css string
local function add_tokens(css)
  quarto.doc.add_html_dependency({
    name = 'kit-tokens',
    version = '1.0.0',
    head = '<style id="kit-tokens">\n' .. css .. '\n</style>',
  })
end

--- Resolve the tokens, report the lifted colours and deliver the tokens.
--- @param meta table Document metadata
--- @return table Metadata
local function deliver(meta)
  local tokens, lifted = {}, {}
  for _, scheme in ipairs({ 'light', 'dark' }) do
    tokens[scheme], lifted[scheme] = palette.kit(scheme)
  end
  local scheme = palette.document_scheme(meta)
  if quarto.doc.is_format('typst') or (quarto.doc.is_format('revealjs') and scheme == 'dark') then
    kit.report(lifted[scheme], ctx)
  else
    if palette.painted_scheme('light') == 'light' then
      kit.report(lifted.light, ctx)
    end
    kit.report(lifted.dark, ctx)
  end

  if quarto.doc.is_format('revealjs') then
    add_tokens(kit.css(tokens[scheme], tokens.dark, DECK))
  elseif quarto.doc.is_format('html') then
    add_tokens(kit.css(tokens.light, tokens.dark, { dark = HTML_DARK }))
  elseif quarto.doc.is_format('typst') then
    local typst_tokens = {}
    for token, value in pairs(tokens[scheme]) do
      typst_tokens[token] = value:sub(2)
    end
    meta['kit-tokens'] = typst_tokens
    local painted = palette.painted_scheme(scheme)
    meta['kit-scheme'] = painted
    meta['kit-preset'] = palette.preset(painted)
  end
  return meta
end

return {
  { Meta = ctx.guard(deliver) },
}
