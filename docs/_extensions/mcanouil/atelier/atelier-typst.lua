--- Atelier - Typst Document Filter
--- @module "atelier-typst"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Give the Typst partials the data of the document.
--- @description Quarto compiles no Sass for Typst, so this filter reads the
--- colours from `palette.lua` and writes them, with the fonts of the preset,
--- the labels, the five report switches, the authors, the workshop motif
--- of `motifs.lua` and the logo of `logo.lua`, into the
--- `atelier-typst-data` metadata. The `typst/tokens.typ` partial writes that
--- value in front of the template, so every partial can read it. The DOI and
--- the keywords go into `atelier-doi` and `atelier-keywords` as Typst
--- strings.
--- The filter also marks each callout with its type and appearance, ends
--- the page of each top-level level-1 heading, marks each `.part` heading,
--- writes inline code with no language with the Atelier code colours, and
--- gives each image its `fig-alt` text as `alt`.

local str = require(quarto.utils.resolve_path('_vendor/quarto-lua-modules/string.lua'):gsub('%.lua$', ''))
local log = require(quarto.utils.resolve_path('_vendor/quarto-lua-modules/logging.lua'):gsub('%.lua$', ''))
local core = require(quarto.utils.resolve_path('workshop/core.lua'):gsub('%.lua$', ''))
local palette = require(quarto.utils.resolve_path('palette.lua'):gsub('%.lua$', ''))
local motifs = require(quarto.utils.resolve_path('motifs.lua'):gsub('%.lua$', ''))
local logo = require(quarto.utils.resolve_path('logo.lua'):gsub('%.lua$', ''))
local icons = require(quarto.utils.resolve_path('icons.lua'):gsub('%.lua$', ''))

--- Name that prefixes each warning.
--- @type string
local EXTENSION_NAME = 'atelier'

--- Keys of the labels, without the `atelier-` prefix.
--- The text comes from the `language` files.
--- @type table<integer, string>
local LABELS = {
  'chapter',
  'part',
  'in-this-chapter',
  'closing-contact',
  'closing-licence',
  'colophon',
  'colophon-typeset',
  'colophon-fonts',
  'author-orcid',
  'duration',
  'answer-page',
  'answers-title',
}

--- The report switches under `extensions.atelier`, each `false` by default.
--- @type table<integer, string>
local SWITCHES = { 'cover', 'toc-page', 'chapter-dividers', 'chapter-contents', 'closing-page' }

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

--- A Typst string literal.
--- @param text string
--- @return string
local function typst_string(text)
  return '"' .. str.escape_typst_string(text) .. '"'
end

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

--- The five switches, as a Typst dictionary of booleans. A value that is not
--- a boolean logs a warning and counts as `false`.
--- @param options table The `extensions.atelier` options
--- @return string
local function switches_code(options)
  local switches = {}
  for _, name in ipairs(SWITCHES) do
    local value = options[name]
    if value == nil or type(value) == 'boolean' then
      switches[name] = value == true and 'true' or 'false'
    else
      log.log_warning(
        EXTENSION_NAME,
        'extensions.atelier.' .. name .. ' must be true or false, but was "' .. str.stringify(value) ..
        '" in ' .. (quarto.doc.input_file or '') .. ', so it is off. Write `' .. name .. ': true` to turn it on.'
      )
      switches[name] = 'false'
    end
  end
  return typst_dict(switches)
end

--- The colour tokens, as a Typst dictionary.
--- @param tokens table<string, table>
--- @return string
local function tokens_code(tokens)
  local entries = {}
  for name, colour in pairs(tokens) do
    entries[name] = typst_colour(colour, tokens.bg)
  end
  return typst_dict(entries)
end

--- The highlighting of one surface: the style of each token function, each
--- colour held at 4.5:1 on the backgrounds, as `html/highlighting.scss` does.
--- @param styles table The token styles of a highlighting theme
--- @param bgs table[] The backgrounds of the code
--- @return string
local function highlighting_code(styles, bgs)
  local entries = {}
  for class, style in pairs(styles) do
    local name = TOKEN_FUNCTIONS[class]
    local held = palette.held_style(style, bgs)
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

--- The font that follows the font of the preset in each role, for the
--- characters that the font of the preset does not have. Typst embeds both
--- fonts in its binary, so they are always available.
--- @type table<string, string>
local FALLBACK_FONTS = {
  base = 'Libertinus Serif',
  headings = 'Libertinus Serif',
  monospace = 'DejaVu Sans Mono',
}

--- The font families of the preset, each followed by its fallback font, as a
--- Typst dictionary of arrays. A brand font is set by the template from the
--- brand data, so it wins.
--- @param preset string
--- @return string
local function fonts_code(preset)
  local fonts = palette.PRESET_FONTS[preset] or {}
  local entries = {}
  for role, fallback in pairs(FALLBACK_FONTS) do
    entries[role] = fonts[role] and typst_array({ typst_string(fonts[role]), typst_string(fallback) }) or 'none'
  end
  return typst_dict(entries)
end

--- The labels of the document language, as a Typst dictionary of strings.
--- @return string
local function labels_code()
  local language = quarto.doc.language or {}
  local entries = {}
  for _, key in ipairs(LABELS) do
    local value = language['atelier-' .. key]
    entries[key] = typst_string(type(value) == 'string' and value or '')
  end
  return typst_dict(entries)
end

--- The authors of the document as a Typst dictionary: each author with the
--- fields of `core.authors`, the affiliation names under the author, and the
--- visible text of the author attributes.
--- @param meta table
--- @return string
local function authors_code(meta)
  local authors = {}
  for _, author in ipairs(core.authors(meta, core.resolve_labels())) do
    local degrees, affiliations, attributes = {}, {}, {}
    for _, degree in ipairs(author.degrees) do
      degrees[#degrees + 1] = typst_string(degree)
    end
    for _, affiliation in ipairs(author.affiliations) do
      affiliations[#affiliations + 1] = typst_string(affiliation.name)
    end
    for _, attribute in ipairs(author.attributes) do
      attributes[#attributes + 1] = typst_string(attribute)
    end
    authors[#authors + 1] = typst_dict({
      name = typst_string(author.name),
      url = author.url and typst_string(author.url) or 'none',
      photo = author.photo and typst_string(author.photo) or 'none',
      alt = author.photo and author.photo_alt ~= '' and typst_string(author.photo_alt) or 'none',
      degrees = typst_array(degrees),
      orcid = typst_string(author.orcid or ''),
      email = typst_string(author.email or ''),
      affiliations = typst_array(affiliations),
      attributes = typst_array(attributes),
      note = author.note and typst_string(author.note) or 'none',
    })
  end
  return typst_dict({ authors = typst_array(authors) })
end

--- The corner motif, as a Typst dictionary of its shapes, colour, opacity
--- factor and size ratios. On a light page the motif takes the accent mark at
--- 85% of its opacities, and on a dark page the accent ink.
--- @param preset string
--- @param tokens table<string, table>
--- @param dark boolean True when the page is dark
--- @return string
local function motif_code(preset, tokens, dark)
  return typst_dict({
    shapes = motifs.typst(motifs.name(preset)),
    ratio = typst_dict({ title = string.format('%g', motifs.RATIO.title), large = string.format('%g', motifs.RATIO.large) }),
    paint = typst_colour(tokens[dark and 'accent-ink' or 'accent-mark'], tokens.bg),
    factor = dark and '100%' or string.format('%g%%', motifs.LIGHT_OPACITY * 100),
  })
end

--- Answer the logo of the document as Typst: its image for the tone of the
--- page, with the alt text (`none` when there is none), or `none`.
--- @param meta table
--- @param dark boolean True when the page is dark
--- @return string
local function logo_code(meta, dark)
  local resolved = logo.resolve(meta)
  if resolved == nil then
    return 'none'
  end
  local image = dark and resolved.dark or resolved.light
  return typst_dict({ path = typst_string(image.path), alt = image.alt ~= '' and typst_string(image.alt) or 'none' })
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
  for kind, name in pairs(core.BLOCKS) do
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
  local lines = {
    '#let atelier-preset = ' .. typst_string(preset),
    '#let atelier-terminal-decoration = ' .. tostring(palette.terminal_decoration(scheme)),
    '#let atelier-tokens = ' .. tokens_code(tokens),
    '#let atelier-highlighting = ' .. typst_dict({
      page = highlighting_code(styles, { tokens.surface }),
      terminal = highlighting_code(terminal_styles, { tokens['terminal-bg'], tokens['terminal-highlight'] }),
    }),
    '#let atelier-preset-fonts = ' .. fonts_code(preset),
    '#let atelier-labels = ' .. labels_code(),
    '#let atelier-switches = ' .. switches_code(options),
    '#let atelier-people = ' .. authors_code(meta),
    '#let atelier-motif-data = ' .. motif_code(preset, tokens, dark),
    '#let atelier-logo = ' .. logo_code(meta, dark),
    '#let atelier-geometry = ' .. geometry_code(preset),
    '#let atelier-icons = ' .. icons.typst(),
    '#let atelier-block-icons = ' .. block_icons_code(),
  }
  meta['atelier-typst-data'] = pandoc.MetaBlocks({ pandoc.RawBlock('typst', table.concat(lines, '\n')) })
  publish_strings(meta)
  return meta
end

-- Quarto's Typst `callout()` call carries no type and no appearance, so each
-- callout gets a marker as the first block of its body, which the `callout`
-- function of `typst/elements.typ` reads.
-- Upstream: https://github.com/quarto-dev/quarto-cli/issues/15414
-- Remove when: the minimum Quarto version includes the fix.

--- Put the type marker in front of the body of a callout.
--- @param callout table The Quarto callout node
--- @return table The callout
local function mark_callout(callout)
  local titled = callout.title ~= nil and not quarto.utils.is_empty_node(callout.title)
  local marker = string.format(
    '#metadata((atelier-callout: %s, appearance: %s, titled: %s))',
    typst_string(callout.type or 'note'),
    typst_string(callout.appearance or 'default'),
    titled and 'true' or 'false'
  )
  local content = pandoc.Blocks({ pandoc.RawBlock('typst', marker) })
  if callout.content ~= nil then
    content:extend(quarto.utils.as_blocks(callout.content))
  end
  callout.content = content
  return callout
end

--- Follow a level-1 heading with the call that ends the page it starts,
--- after the switches. A `.part` heading is a book part: it has no number,
--- and the template gives it a part divider.
--- @param header pandoc.Header
--- @return pandoc.Blocks
local function mark_chapter(header)
  local blocks = pandoc.Blocks({})
  if header.classes:includes('part') then
    if not header.classes:includes('unnumbered') then
      header.classes:insert('unnumbered')
    end
    blocks:insert(pandoc.RawBlock('typst', '#atelier-part-next.update(true)'))
  end
  blocks:insert(header)
  blocks:insert(pandoc.RawBlock('typst', '#atelier-chapter-end()'))
  return blocks
end

--- Mark a level-1 heading inside a block, such as a callout or a div with an
--- id, with `bookmarked: true`, which `atelier-chapter` of `typst/toc.typ`
--- reads: Typst allows no page break inside a container, so the heading gets
--- no chapter page. An `unlisted` heading has no chapter page anyway.
--- @param header pandoc.Header
--- @return pandoc.Blocks|nil
local function mark_nested_chapter(header)
  if header.classes:includes('unlisted') then
    return nil
  end
  return pandoc.Blocks({
    pandoc.RawBlock('typst', '#[#set heading(bookmarked: true)'),
    header,
    pandoc.RawBlock('typst', ']'),
  })
end

--- The filter that marks each level-1 heading inside a block as nested.
--- @type table
local NESTED_CHAPTERS = {
  Header = function(header)
    if header.level == 1 then
      return mark_nested_chapter(header)
    end
  end,
}

--- Give the chapter features to the level-1 headings of the top-level block
--- list only, and mark the level-1 headings inside a block as nested. Pandoc
--- writes a div with an identifier or a class as a Typst container. The
--- workshop writer has already put the content of each workshop block in the
--- top-level list, and marks its level-1 headings with the `atelier-nested`
--- class.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc
local function mark_chapters(doc)
  local blocks = pandoc.Blocks({})
  for _, block in ipairs(doc.blocks) do
    if block.t == 'Header' and block.level == 1 and block.classes:includes('atelier-nested') then
      blocks:extend(mark_nested_chapter(block) or { block })
    elseif block.t == 'Header' and block.level == 1 then
      blocks:extend(mark_chapter(block))
    else
      blocks:insert(block:walk(NESTED_CHAPTERS))
    end
  end
  doc.blocks = blocks
  return doc
end

--- Write inline code with the Atelier code colours. Code with a language
--- that Pandoc highlights keeps that highlighting, in the same box.
--- @param code pandoc.Code
--- @return pandoc.RawInline|pandoc.Inlines
local function inline_code(code)
  if core.has_highlighted_class(code) then
    return pandoc.Inlines({ pandoc.RawInline('typst', '#atelier-inline-box['), code, pandoc.RawInline('typst', ']') })
  end
  return pandoc.RawInline('typst', '#atelier-inline-code(' .. typst_string(code.text) .. ')')
end


-- Quarto drops `fig-alt` in Typst for an image with `fig-align` and no
-- caption, so the PDF/UA-1 compile stops on an image with no alt text. This
-- copies `fig-alt` into `alt`, which Quarto keeps.
-- Upstream: https://github.com/quarto-dev/quarto-cli/issues/14187
-- Remove when: the minimum Quarto version includes the fix.

--- Give an image its `fig-alt` text as `alt` when it has no `alt` of its own.
--- @param image pandoc.Image
--- @return pandoc.Image|nil
local function keep_figure_alt(image)
  local alt = image.attributes['fig-alt']
  if alt == nil or image.attributes['alt'] ~= nil then
    return nil
  end
  image.attributes['alt'] = alt
  return image
end

return {
  { Meta = publish },
  {
    Callout = mark_callout,
    Code = inline_code,
    Image = keep_figure_alt,
  },
  { Pandoc = mark_chapters },
}
