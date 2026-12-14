--- Atelier - Typst Document Filter
--- @module "atelier-typst"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Give the Typst partials the data of the document.
--- @description Quarto compiles no Sass for Typst, so this filter reads the
--- colours from `palette.lua` and writes them, with the fonts of the preset,
--- the five report switches, the depth of the chapter contents,
--- the authors of `common/lua/authors.lua`, the corner motif of
--- `common/lua/motifs.lua` and the logo of `logo.lua`, into the
--- `atelier-typst-data` metadata. The `typst/data.typ` partial writes that
--- value in front of the template, so every partial can read it. The common
--- labels go into `kit-labels`, which the template defines before the common
--- partials; the abstract and keywords labels take the Quarto labels of the
--- document language when the `language` metadata does not set them. The DOI and the keywords go into `atelier-doi` and
--- `atelier-keywords` as Typst strings.
--- The filter also marks each callout with its type and appearance, marks
--- the chapters, the parts and the nested level-1 headings with
--- `common/lua/chapters.lua`, and writes inline code with no language with
--- the Atelier code colours.

local atelier = require(quarto.utils.resolve_path('kit.lua'):gsub('%.lua$', ''))
local ctx = atelier.ctx
local loader = atelier.loader
local str = loader.vendor('string')
local core = require(quarto.utils.resolve_path('workshop/core.lua'):gsub('%.lua$', ''))
local palette = require(quarto.utils.resolve_path('palette.lua'):gsub('%.lua$', ''))
local kit = loader.common('palette')
local fonts = loader.common('fonts')
local motifs = require(quarto.utils.resolve_path('motifs.lua'):gsub('%.lua$', ''))
local common_motifs = loader.common('motifs')
local chapters = loader.common('chapters')
local typst_pdfua = loader.common('typst-pdfua')
local logo = loader.common('logo')
local authors = loader.common('authors')
local escape = loader.common('escape')
local terminal = loader.common('terminal')
local icons = require(quarto.utils.resolve_path('icons.lua'):gsub('%.lua$', ''))
local furniture = require(quarto.utils.resolve_path('furniture.lua'):gsub('%.lua$', ''))
local slots = loader.common('slots')

--- The Typst report switch of each report switch under
--- `extensions.atelier`, each `false` by default.
--- @type table<integer, { [1]: string, [2]: string }>
local SWITCHES = {
  { 'cover', 'cover' },
  { 'toc-page', 'contents' },
  { 'chapter-dividers', 'dividers' },
  { 'chapter-contents', 'chapter-contents' },
  { 'closing-page', 'closing' },
}

--- The Typst function of each Pandoc highlighting class.
--- @type table<string, string>
local TOKEN_FUNCTIONS = {
  [''] = 'NormalTok', kw = 'KeywordTok', dt = 'DataTypeTok', dv = 'DecValTok', bn = 'BaseNTok',
  fl = 'FloatTok', cn = 'ConstantTok', ch = 'CharTok', sc = 'SpecialCharTok', st = 'StringTok',
  vs = 'VerbatimStringTok', ss = 'SpecialStringTok', im = 'ImportTok', co = 'CommentTok',
  ['do'] = 'DocumentationTok', an = 'AnnotationTok', cv = 'CommentVarTok', ot = 'OtherTok',
  fu = 'FunctionTok', va = 'VariableTok', cf = 'ControlFlowTok', op = 'OperatorTok',
  bu = 'BuiltInTok', ex = 'ExtensionTok', pp = 'PreprocessorTok', at = 'AttributeTok',
  re = 'RegionMarkerTok', ['in'] = 'InformationTok', wa = 'WarningTok', al = 'AlertTok',
  er = 'ErrorTok',
}

local typst_string = escape.typst_string

--- A Typst dictionary of `name: value` entries, sorted by name.
--- @param entries table<string, string> Each value is already Typst code
--- @return string
local function typst_dict(entries)
  local names = {}
  for name in pairs(entries) do
    names[#names + 1] = name
  end
  table.sort(names)
  if #names == 0 then
    return '(:)'
  end
  local parts = {}
  for _, name in ipairs(names) do
    parts[#parts + 1] = typst_string(name) .. ': ' .. entries[name]
  end
  return '(' .. table.concat(parts, ', ') .. ')'
end

--- A Typst array of values that are already Typst code.
--- @param items string[]
--- @return string
local function typst_array(items)
  if #items == 0 then
    return '()'
  end
  return '(' .. table.concat(items, ', ') .. ',)'
end

--- A Typst colour from a palette colour.
--- @param colour table
--- @param bg table The background under a translucent colour
--- @return string
local function typst_colour(colour, bg)
  return 'rgb("' .. palette.hex(colour, bg) .. '")'
end

--- The five switches, as a Typst dictionary of booleans under the common
--- names. A value that is not a boolean logs a warning and counts as `false`.
--- @param options table The `extensions.atelier` options
--- @return string
local function switches_code(options)
  local switches = {}
  for _, names in ipairs(SWITCHES) do
    local name, common = names[1], names[2]
    local value = options[name]
    if value ~= nil and type(value) ~= 'boolean' then
      ctx.warn('extensions.atelier.' .. name .. ' must be true or false, but was "' .. str.stringify(value) ..
        '" in ' .. (quarto.doc.input_file or '') .. ', so it is off. Write `' .. name .. ': true` to turn it on.'
      )
    end
    switches[common] = value == true and 'true' or 'false'
  end
  return typst_dict(switches)
end

--- The colour tokens that `kit-tokens` does not give, as a Typst dictionary.
--- @param tokens table<string, table>
--- @return string
local function tokens_code(tokens)
  local entries = {}
  for name, colour in pairs(tokens) do
    if palette.KIT_NAMES[name] == nil then
      entries[name] = typst_colour(colour, tokens.bg)
    end
  end
  return typst_dict(entries)
end

--- The common token of each Atelier token that `kit-tokens` gives, as a
--- Typst dictionary of strings.
--- @return string
local function kit_names_code()
  local entries = {}
  for name, token in pairs(palette.KIT_NAMES) do
    entries[name] = typst_string(token)
  end
  return typst_dict(entries)
end

--- The highlighting of one surface: the style of each token function, each
--- colour held at 4.5:1 on the backgrounds, as `html/highlighting.scss` does.
--- @param styles table The token styles of a highlighting theme
--- @param bgs string[] The backgrounds of the code, as hex colours
--- @return string
local function highlighting_code(styles, bgs)
  local entries = {}
  for class, style in pairs(styles) do
    local name = TOKEN_FUNCTIONS[class]
    local held = kit.held_style(style, bgs)
    if name ~= nil and held ~= nil then
      entries[name] = typst_dict({
        fill = 'rgb("' .. held.colour .. '")',
        weight = typst_string(held.bold and 'bold' or 'regular'),
        style = typst_string(held.italic and 'italic' or 'normal'),
        underline = held.underline and 'true' or 'false',
      })
    end
  end
  return typst_dict(entries)
end

--- The font families of the preset, each followed by the font that Typst
--- embeds for the role (`fonts.FALLBACK`), as a Typst dictionary of arrays.
--- A brand font is set by the template from the brand data, so it wins.
--- @param preset string
--- @return string
local function fonts_code(preset)
  local families = palette.PRESET_FONTS[preset] or {}
  local entries = {}
  for role in pairs(fonts.FALLBACK) do
    local items = {}
    for _, name in ipairs(fonts.typst_list(families[role], nil, role)) do
      items[#items + 1] = typst_string(name)
    end
    entries[role] = families[role] and typst_array(items) or 'none'
  end
  return typst_dict(entries)
end

--- The corner motif, as a Typst dictionary of its name, shapes, colour,
--- opacity strength and size ratios. On a light page the motif takes the
--- accent mark at 85% of its opacities, and on a dark page the accent ink.
--- @param preset string
--- @param tokens table<string, table>
--- @param dark boolean True when the page is dark
--- @return string
local function motif_code(preset, tokens, dark)
  local name = motifs.name(preset)
  return typst_dict({
    name = typst_string(name),
    shapes = common_motifs.typst(name, ctx),
    ratio = typst_dict({ title = string.format('%g', motifs.RATIO.title), large = string.format('%g', motifs.RATIO.large) }),
    paint = typst_colour(tokens[dark and 'accent-ink' or 'accent-mark'], tokens.bg),
    strength = dark and '1' or string.format('%g', motifs.LIGHT_OPACITY),
  })
end

--- Answer the logo of the document as Typst: a function that takes the
--- arguments of `image()`, with the image of the scheme of the page, or
--- `none`.
--- @param meta table
--- @param dark boolean True when the page is dark
--- @return string
local function logo_code(meta, dark)
  local resolved = logo.resolve(meta, nil, ctx)
  if resolved == nil then
    return 'none'
  end
  return logo.typst(resolved, dark and 'dark' or 'light')
end

--- The block geometry of a preset, as a Typst dictionary of lengths: the CSS
--- px of `palette.geometry` at 0.75pt each.
--- @param preset string
--- @return string
local function geometry_code(preset)
  local entries = {}
  for name, px in pairs(palette.geometry(preset)) do
    entries[name] = string.format('%gpt', px * 0.75)
  end
  return typst_dict(entries)
end

--- The head icon of each block kind, as a Typst dictionary of icon names.
--- @return string
local function block_icons_code()
  local entries = {}
  for kind, name in pairs(core.ICONS) do
    entries[kind] = typst_string(name)
  end
  return typst_dict(entries)
end

--- The text of a metadata value, with straight quotes where the source has
--- them, as Typst shows them.
--- @param value any A metadata value
--- @return string
local function meta_text(value)
  if pandoc.utils.type(value) == 'Inlines' then
    value = value:walk({
      Quoted = function(quoted)
        local mark = quoted.quotetype == 'SingleQuote' and "'" or '"'
        local inlines = pandoc.Inlines({ pandoc.Str(mark) })
        inlines:extend(quoted.content)
        inlines:insert(pandoc.Str(mark))
        return inlines
      end,
    })
  end
  return str.stringify(value)
end

-- Pandoc's template variables hold Typst markup escapes (`snake\_case`), which
-- are kept as they are inside a string literal, so the DOI and the keywords
-- reach the PDF metadata with their backslashes. This writes them as literals.
-- Upstream: https://github.com/quarto-dev/quarto-cli/issues/15056
-- Remove when: the minimum Quarto version includes the fix.

--- Write the DOI and the keywords as Typst string literals, for
--- `typst/typst-show.typ`.
--- @param meta table
local function publish_strings(meta)
  if meta.doi ~= nil then
    meta['atelier-doi'] = pandoc.RawInline('typst', typst_string(meta_text(meta.doi)))
  end
  local keywords = meta.keywords
  if keywords == nil then
    return
  end
  if pandoc.utils.type(keywords) ~= 'List' then
    keywords = { keywords }
  end
  local items = {}
  for _, keyword in ipairs(keywords) do
    items[#items + 1] = typst_string(meta_text(keyword))
  end
  meta['atelier-keywords'] = pandoc.RawInline('typst', typst_array(items))
end

--- Kit labels that take the Quarto label: `labels` of the metadata, which
--- follows `abstract-title` and `keywords-title`, then the Quarto language.
local QUARTO_LABELS = {
  ['kit-abstract'] = { field = 'abstract', language = 'section-title-abstract' },
  ['kit-keywords'] = { field = 'keywords', language = 'title-block-keywords' },
}

--- Answer the common labels for Typst. A `language` value wins; otherwise the
--- abstract and keywords labels are the Quarto labels, so a language that
--- Quarto translates and the common labels lack keeps its own text.
--- @param meta pandoc.Meta
--- @return table<string, string>
local function typst_labels(meta)
  local all = atelier.labels()
  local language = quarto.doc.language or {}
  local quarto_labels = meta.labels or {}
  for key, source in pairs(QUARTO_LABELS) do
    if type(language[key]) ~= 'string' then
      local value = quarto_labels[source.field]
      if value ~= nil then
        all[key] = pandoc.utils.stringify(value)
      elseif type(language[source.language]) == 'string' then
        all[key] = language[source.language]
      end
    end
  end
  return all
end

--- Answer the default slots of a Typst page: the title and the chapter in
--- the header; the first affiliation of the first author, the rights and the
--- logo in the footer. The affiliation is no slot field, so it is text.
--- @param people KitAuthor[]
--- @return { header: table, footer: table }
local function typst_defaults(people)
  local affiliation = people[1] and people[1].affiliations[1]
  local organisation = (affiliation and affiliation.name ~= '') and pandoc.Inlines(affiliation.name) or ''
  return {
    header = { left = 'title', centre = '', right = 'chapter' },
    footer = { left = organisation, centre = 'rights', right = 'logo' },
  }
end

--- Write the header and the footer slots, `atelier-header-shown` (a slot of
--- the header has content), and `atelier-page-line`. When no slot names
--- `page`, the page number fills the centre slot of the footer if that slot
--- is empty, also when the whole footer is empty; else it goes on its own
--- line below the footer.
--- @param meta table
--- @param people KitAuthor[]
--- @param has_logo boolean
local function publish_furniture(meta, people, has_logo)
  local chosen = furniture.read(meta, typst_defaults(people))
  local resolve = furniture.resolver(meta, 'typst', has_logo and 'atelier-logo' or nil)
  local resolved = {}
  for _, part in ipairs(slots.PARTS) do
    resolved[part] = {}
    for _, slot in ipairs(slots.SLOTS) do
      resolved[part][slot] = furniture.content(chosen[part][slot], resolve)
    end
  end
  local page_line = not (slots.names_field(chosen.header, 'page') or slots.names_field(chosen.footer, 'page'))
  if page_line and #resolved.footer.centre == 0 then
    resolved.footer.centre = furniture.content({ kind = 'field', value = 'page' }, resolve)
    page_line = false
  end
  for _, part in ipairs(slots.PARTS) do
    local delivered = {}
    for _, slot in ipairs(slots.SLOTS) do
      delivered[slot] = pandoc.MetaInlines(resolved[part][slot])
    end
    meta['atelier-' .. part] = pandoc.MetaMap(delivered)
  end
  local header = resolved.header
  meta['atelier-header-shown'] = #header.left + #header.centre + #header.right > 0
  meta['atelier-page-line'] = page_line
end

--- Write the document data into `atelier-typst-data`.
--- @param meta table
--- @return table
local function publish(meta)
  local options = core.read_options(meta)
  local scheme = palette.document_scheme(meta)
  local painted = palette.painted_scheme(scheme)
  local preset = palette.preset(painted)
  local tokens = palette.tokens(scheme)
  local styles = palette.highlighting(preset, painted)
  local dark = palette.tone(tokens.bg) == 'dark'
  local terminal_styles = palette.highlighting(preset, 'dark')
  local people = authors.collect(meta, ctx)
  local logo_typst = logo_code(meta, dark)
  local lines = {
    '#let atelier-preset = ' .. typst_string(preset),
    '#let atelier-terminal-decoration = ' .. tostring(palette.terminal_decoration(scheme)),
    '#let atelier-tokens = ' .. tokens_code(tokens),
    '#let atelier-kit-names = ' .. kit_names_code(),
    '#let atelier-highlighting = ' .. typst_dict({
      page = highlighting_code(styles, { palette.hex(tokens.surface, tokens.bg) }),
      terminal = highlighting_code(terminal_styles, {
        palette.hex(tokens['terminal-bg'], tokens.bg),
        palette.hex(tokens['terminal-highlight'], tokens.bg),
      }),
    }),
    '#let atelier-preset-fonts = ' .. fonts_code(preset),
    '#let atelier-switches = ' .. switches_code(options),
    '#let atelier-chapter-depth = ' .. tostring(chapters.toc_depth({
      ['chapter-toc-depth'] = options['chapter-toc-depth'] ~= nil and str.stringify(options['chapter-toc-depth']) or nil,
    }, ctx)),
    '#let atelier-authors = ' .. authors.typst(people, ctx),
    '#let atelier-motif-data = ' .. motif_code(preset, tokens, dark),
    '#let atelier-logo = ' .. logo_typst,
    '#let atelier-geometry = ' .. geometry_code(preset),
    '#let atelier-icons = ' .. icons.typst(),
    '#let atelier-block-icons = ' .. block_icons_code(),
  }
  meta['atelier-typst-data'] = pandoc.MetaBlocks({ pandoc.RawBlock('typst', table.concat(lines, '\n')) })
  meta['kit-labels'] = pandoc.RawInline('typst', escape.typst_literal(typst_labels(meta)))
  publish_strings(meta)
  publish_furniture(meta, people, logo_typst ~= 'none')
  return meta
end

--- Mark the parts, the nested level-1 headings and the chapters. Atelier
--- dividers have no introduction line.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc
local function mark_chapters(doc)
  local blocks = chapters.mark_parts(doc.blocks)
  blocks = chapters.mark_nested(blocks)
  doc.blocks = chapters.mark_chapters(blocks, { intro = false })
  return doc
end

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
  { Meta = ctx.guard(publish) },
  {
    Callout = typst_pdfua.mark_callout,
    Code = inline_code,
  },
  { Pandoc = mark_chapters },
}
