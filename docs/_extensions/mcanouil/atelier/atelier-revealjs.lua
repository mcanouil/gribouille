--- Atelier - Reveal.js Deck Filter
--- @module "atelier-revealjs"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Give a Reveal.js deck the Atelier tokens and the shared slide types.
--- @description Quarto gives the Sass of a Reveal.js theme no brand
--- `defaults.bootstrap.defaults`, so the deck Sass cannot read the preset,
--- and it cannot read `brand-mode` either. This filter reads the colours from
--- `palette.lua` and writes them as `--atelier-*` custom properties: once for
--- the deck, in the scheme of `brand-mode`, and once for the slides with the
--- `dark` class, in the dark scheme. It also writes the fonts of the preset,
--- the highlighting colours, held at 4.5:1 on the code surfaces, and the
--- colours of the corner motif. The rules of `revealjs/deck.scss` and
--- `_vendor/quarto-kit/deck.scss` read these properties.
--- The slide types come from `_vendor/quarto-kit/deck.lua`: each level-1 heading
--- starts a flat section slide with no number, each `.dark` slide gets the
--- dark scheme, the title slide gets the `kit-title-slide` metadata of
--- `_vendor/quarto-kit/title-slide.html`, and the footer gets three slots: the
--- title on the left, the footer of the author in the centre, and the
--- copyright, the licence, the logo and the slide number on the right.

local palette = require(quarto.utils.resolve_path('palette.lua'):gsub('%.lua$', ''))
local atelier = require(quarto.utils.resolve_path('kit.lua'):gsub('%.lua$', ''))
local kit = atelier.loader.common('palette')
local logo = atelier.loader.common('logo')
local authors = atelier.loader.common('authors')
local deck_base = atelier.loader.common('deck')
local furniture = require(quarto.utils.resolve_path('furniture.lua'):gsub('%.lua$', ''))
local motifs = require(quarto.utils.resolve_path('motifs.lua'):gsub('%.lua$', ''))
local icons = require(quarto.utils.resolve_path('icons.lua'):gsub('%.lua$', ''))

--- The fallback family of each font role.
--- @type table<string, string>
local FALLBACK_FONTS = { base = 'sans-serif', headings = 'sans-serif', monospace = 'monospace' }

--- The Reveal.js, Quarto and a11y plugin properties that the theme paints
--- from, and the token of each.
--- @type table<string, string>
local THEME_PROPERTIES = {
  ['--r-background-color'] = 'bg',
  ['--r-main-color'] = 'fg',
  ['--r-heading-color'] = 'heading',
  ['--r-link-color'] = 'link',
  ['--r-link-color-hover'] = 'link-hover',
  ['--r-link-color-dark'] = 'link',
  ['--r-selection-background-color'] = 'accent-fill',
  ['--r-selection-color'] = 'on-accent',
  ['--quarto-body-bg'] = 'bg',
  ['--quarto-body-color'] = 'fg',
  ['--quarto-text-muted'] = 'muted',
  ['--quarto-border-color'] = 'border',
  ['--a11y-accent'] = 'focus',
}

--- The `data-state` of a section slide that is not dark: the frame takes
--- the colours of the section surface.
--- @type string
local SECTION_STATE = 'atelier-section-state'

--- The `data-state` of the section slides, which show no slide number.
--- @type string
local NO_NUMBER_STATE = 'atelier-no-number-state'

--- The heading level of the slides. Quarto sets it to 2 unless the author
--- sets `slide-level`.
--- @type integer
local SLIDE_LEVEL = PANDOC_WRITER_OPTIONS.slide_level or 2

--- The default footer slots of an Atelier deck, which
--- `extensions.atelier.footer` overrides slot by slot: the title on the left,
--- the footer of the author in the centre, and the copyright and the licence,
--- the slide number and the logo on the right. `revealjs/slide-number.html` moves the
--- slide number into the right slot, and `revealjs/deck.scss` puts it
--- between the copyright and the licence and the logo.
--- @type { header: table, footer: table }
local FURNITURE = {
  header = { left = '', centre = '', right = '' },
  footer = { left = 'title', centre = '', right = { 'rights', 'logo', 'page' } },
}

--- @type string Warning when the right footer slot has no slide number.
local SLIDE_NUMBER_WARNING = 'the deck footer has no "page" in its right slot, so the slide number is off; '
  .. 'set extensions.atelier.footer.right to page to show it.'

--- The footer slots that show their full text as a tooltip, as their text
--- can be cut.
--- @type table<string, boolean>
local TOOLTIP_SLOTS = { ['kit-slot-left'] = true, ['kit-slot-centre'] = true }

--- Sorted keys of a table.
--- @param entries table
--- @return string[]
local function sorted_keys(entries)
  local names = {}
  for name in pairs(entries) do
    names[#names + 1] = name
  end
  table.sort(names)
  return names
end

--- The declarations of the tokens of one scheme, with the properties that
--- the theme paints from. A token of `palette.KIT_NAMES` takes its `--kit-*`
--- token, which `atelier-palette.lua` writes on the same selectors.
--- @param tokens table<string, table>
--- @return string[]
local function token_declarations(tokens)
  local lines = {}
  for _, name in ipairs(sorted_keys(tokens)) do
    local value = palette.KIT_NAMES[name] and ('var(--kit-' .. palette.KIT_NAMES[name] .. ')') or palette.css(tokens[name])
    lines[#lines + 1] = '  --atelier-' .. name .. ': ' .. value .. ';'
  end
  for _, property in ipairs(sorted_keys(THEME_PROPERTIES)) do
    lines[#lines + 1] = '  ' .. property .. ': var(--atelier-' .. THEME_PROPERTIES[property] .. ');'
  end
  return lines
end

--- The rules of one highlighting map under a scope. Each colour is held at
--- 4.5:1 on every background, as `html/highlighting.scss` does. The Normal
--- colour goes on every span, and the class rules outrank it.
--- @param styles table The token styles of a highlighting theme
--- @param scope string The selector of the code
--- @param bgs string[] The backgrounds of the code, of one tone, as hex colours
--- @param normal string|nil The Normal colour, which replaces the one of the map
--- @return string[]
local function highlighting_rules(styles, scope, bgs, normal)
  local rules = {}
  for _, class in ipairs(sorted_keys(styles)) do
    local held = kit.held_style(styles[class], bgs)
    if held ~= nil then
      local declarations
      if class == '' then
        declarations = { 'color: ' .. (normal or held.colour) }
      else
        declarations = {
          'color: ' .. held.colour,
          'background-color: transparent',
          'font-weight: ' .. (held.bold and 'bold' or 'normal'),
          'font-style: ' .. (held.italic and 'italic' or 'normal'),
          'text-decoration: ' .. (held.underline and 'underline' or 'none'),
        }
      end
      local selector = scope .. ' code span' .. (class ~= '' and ('.' .. class) or '')
      rules[#rules + 1] = selector .. ' { ' .. table.concat(declarations, '; ') .. '; }'
    end
  end
  return rules
end

--- The highlighting of one scheme: the page map on the code surfaces, and
--- the dark map on the terminal surfaces, with the terminal ink as Normal.
--- @param scope string The scope of the scheme
--- @param scheme string `light` or `dark`
--- @param tokens table<string, table> The tokens of the scheme
--- @return string[]
local function scheme_highlighting(scope, scheme, tokens)
  local painted = palette.painted_scheme(scheme)
  local preset = palette.preset(painted)
  local rules = highlighting_rules(
    palette.highlighting(preset, painted),
    scope .. ' pre',
    {
      palette.hex(tokens.surface, tokens.bg),
      palette.hex(tokens['surface-strong'], tokens.bg),
      palette.hex(tokens.bg, tokens.bg),
      palette.hex(tokens['accent-soft'], tokens.bg),
    },
    nil
  )
  for _, rule in ipairs(highlighting_rules(
    palette.highlighting(preset, 'dark'),
    scope .. ' pre.kit-terminal',
    { palette.hex(tokens['terminal-bg'], tokens.bg), palette.hex(tokens['terminal-highlight'], tokens.bg) },
    palette.hex(tokens['terminal-fg'], tokens['terminal-bg'])
  )) do
    rules[#rules + 1] = rule
  end
  return rules
end

--- The font declarations of the preset, for the roles that the brand does
--- not set. A brand with a base font and no heading font gets its base font
--- on the headings, as in HTML and Typst. Quarto gives that brand font to
--- `--r-main-font` only. Quarto gives the deck Sass the brand of
--- `brand-mode` only, with no fallback to the light brand.
--- @param scheme string `light` or `dark`
--- @return string[]
local function font_declarations(scheme)
  local fonts = palette.PRESET_FONTS[palette.preset(palette.painted_scheme(scheme))] or {}
  local lines = {}
  for _, role in ipairs({ 'base', 'headings', 'monospace' }) do
    if role == 'headings' and palette.brand_sets_font(scheme, 'base') and not palette.brand_sets_font(scheme, 'headings') then
      lines[#lines + 1] = '  --atelier-font-headings: var(--r-main-font);'
    elseif fonts[role] ~= nil and not palette.brand_sets_font(scheme, role) then
      lines[#lines + 1] = string.format('  --atelier-font-%s: "%s", %s;', role, fonts[role], FALLBACK_FONTS[role])
    end
  end
  return lines
end

--- The rules of the motif of a deck, which `_vendor/quarto-kit/deck.scss` draws:
--- the mask of the preset, and its size on the title slide and on the
--- section slides. Also its colour, its opacity and its image in that
--- colour, which the print export draws in place of the mask, on the title
--- slide, on the section slides and on the dark section slides, after the
--- surface that `mark_slide` paints. A light surface takes the mark at
--- `motifs.LIGHT_OPACITY`, and a dark one the ink, or the chrome mark on a
--- section slide. The motif sits on the slide background, outside the slide,
--- so the colours are written as they resolve, not as the tokens of a slide.
--- A section slide also gets the mask and the size of the float of
--- `revealjs/deck.scss`, which keeps its text clear of the motif.
--- The size selectors name `.backgrounds`, or the page of a PDF export,
--- where Reveal.js moves the background, so they win over the default
--- sizes of `_vendor/quarto-kit/deck.scss`.
--- @param scheme string The scheme of the deck
--- @param tokens table<string, table> The tokens of the deck
--- @param dark table<string, table> The tokens of the dark slides
--- @return string[]
local function motif_rules(scheme, tokens, dark)
  local preset = palette.preset(palette.painted_scheme(scheme))
  local motif = '.' .. deck_base.MOTIF_CLASS
  local section = '.' .. deck_base.SECTION_CLASS
  local background = '.reveal .slide-background' .. motif
  local sized = ':is(.reveal .backgrounds, html.print-pdf .reveal .pdf-page) .slide-background' .. motif
  local slide = '.reveal .slides section' .. section .. motif
  local lines = {
    background .. ', ' .. slide .. ' {',
    '  --kit-motif: ' .. motifs.mask(motifs.name(preset)) .. ';',
    '}',
    sized .. ' {',
    '  --kit-motif-size: ' .. string.format('%g', motifs.RATIO.title) .. ';',
    '}',
    sized .. section .. ', ' .. slide .. ' {',
    '  --kit-motif-size: ' .. string.format('%g', motifs.RATIO.large) .. ';',
    '}',
  }
  local surfaces = {
    { scope = background, palette = tokens, surface = 'bg', light = 'accent-mark', dark = 'accent-ink' },
    { scope = background .. section, palette = tokens, surface = 'navbar-bg', light = 'navbar-accent-mark', dark = 'navbar-accent-mark' },
    { scope = background .. section .. '.' .. deck_base.DARK_CLASS, palette = dark, surface = 'navbar-bg', light = 'navbar-accent-mark', dark = 'navbar-accent-mark' },
  }
  for _, entry in ipairs(surfaces) do
    local values = entry.palette
    local is_dark = palette.tone(values[entry.surface]) == 'dark'
    local paint = values[is_dark and entry.dark or entry.light]
    lines[#lines + 1] = entry.scope .. ' {'
    local hex = palette.hex(paint, values[entry.surface])
    lines[#lines + 1] = '  --kit-motif-paint: ' .. hex .. ';'
    lines[#lines + 1] = '  --kit-motif-image: ' .. motifs.image(motifs.name(preset), hex) .. ';'
    lines[#lines + 1] = '  --kit-motif-opacity: ' .. (is_dark and '1' or string.format('%g', motifs.LIGHT_OPACITY)) .. ';'
    lines[#lines + 1] = '}'
  end
  return lines
end

--- Answer true when an option is off, or is a map whose `key` is false.
--- @param value any
--- @param key string
--- @return boolean
local function turned_off(value, key)
  return value == false or (type(value) == 'table' and value[key] == false)
end

--- The number of buttons at the left of the bottom row. Quarto draws the
--- menu button unless `menu` or `menu.openButton` is false, and the two
--- chalkboard buttons when `chalkboard` is set and `chalkboard.buttons` is
--- not false.
--- @param meta table
--- @return integer
local function left_buttons(meta)
  local count = turned_off(meta.menu, 'openButton') and 0 or 1
  if meta.chalkboard and not turned_off(meta.chalkboard, 'buttons') then
    count = count + 2
  end
  return count
end

--- The rules that show the dark image of the logo on dark surfaces: every
--- slide of a dark deck, or else a `.dark` slide and, when its background
--- is dark, a section slide. In a dark deck, light section slides keep the
--- light image.
--- @param page_dark boolean True when the deck is dark
--- @param section_dark boolean True when the section slides are dark
--- @return string[]
local function logo_rules(page_dark, section_dark)
  local show = function(scopes, shown, hidden)
    local scope = ':is(' .. table.concat(scopes, ', ') .. ')'
    return {
      scope .. ' .kit-logo-' .. hidden .. ' { display: none; }',
      scope .. ' .kit-logo-' .. shown .. ' { display: inline-block; }',
    }
  end
  -- On screen, the state of the current slide is on the viewport. In a PDF
  -- export, the viewport has the states of every slide, so the rule keys on
  -- the slide of each page.
  local state = function(name, slide)
    return {
      'html:not(.print-pdf) .' .. name .. ' .reveal',
      atelier.deck_print_page(slide),
    }
  end
  if not page_dark then
    local scopes = state(deck_base.DARK_STATE, '.' .. deck_base.DARK_CLASS)
    if section_dark then
      for _, scope in ipairs(state(SECTION_STATE, '.' .. deck_base.SECTION_CLASS)) do
        scopes[#scopes + 1] = scope
      end
    end
    return show(scopes, 'dark', 'light')
  end
  local rules = show({ ':root .reveal' }, 'dark', 'light')
  if not section_dark then
    local light = state(SECTION_STATE, '.' .. deck_base.SECTION_CLASS .. ':not(.' .. deck_base.DARK_CLASS .. ')')
    for _, rule in ipairs(show(light, 'light', 'dark')) do
      rules[#rules + 1] = rule
    end
  end
  return rules
end

--- The style element of the deck: the tokens, the block geometry and the
--- masks of the block icons.
--- @param scheme string The scheme of the deck
--- @param tokens table<string, table> The tokens of the deck
--- @param dark table<string, table> The tokens of the dark slides
--- @param state { logo: table|nil, section_dark: boolean } The deck state
--- @param buttons integer The number of buttons at the left of the bottom row
--- @return string
local function deck_style(scheme, tokens, dark, state, buttons)
  local lines = { '<style id="atelier-deck-tokens">', atelier.DECK_SCOPES.light .. ' {' }
  lines[#lines + 1] = '  --atelier-row-buttons: ' .. buttons .. ';'
  local geometry = palette.geometry(palette.preset(palette.painted_scheme(scheme)))
  lines[#lines + 1] = string.format('  --atelier-block-radius: %gpx;', geometry['block-radius'])
  lines[#lines + 1] = string.format('  --atelier-checkpoint-bar: %gpx;', geometry['checkpoint-bar'])
  for _, line in ipairs(token_declarations(tokens)) do
    lines[#lines + 1] = line
  end
  for _, line in ipairs(font_declarations(scheme)) do
    lines[#lines + 1] = line
  end
  lines[#lines + 1] = '}'
  lines[#lines + 1] = atelier.DECK_SCOPES.dark_all .. ' {'
  for _, line in ipairs(token_declarations(dark)) do
    lines[#lines + 1] = line
  end
  lines[#lines + 1] = '}'
  for _, name in ipairs(sorted_keys(icons.PATHS)) do
    lines[#lines + 1] = '.reveal .slides .kit-ws-head .bi-' .. name .. ' { mask-image: ' .. icons.mask(name) .. '; }'
  end
  for _, rule in ipairs(scheme_highlighting('.reveal .slides', scheme, tokens)) do
    lines[#lines + 1] = rule
  end
  for _, rule in ipairs(scheme_highlighting(atelier.DECK_SCOPES.dark, 'dark', dark)) do
    lines[#lines + 1] = rule
  end
  for _, line in ipairs(motif_rules(scheme, tokens, dark)) do
    lines[#lines + 1] = line
  end
  if state.logo ~= nil then
    for _, line in ipairs(logo_rules(palette.tone(tokens.bg) == 'dark', state.section_dark)) do
      lines[#lines + 1] = line
    end
  end
  lines[#lines + 1] = '</style>'
  return table.concat(lines, '\n')
end

--- What the block handlers read: the background of the section slides and
--- whether it is dark, the backgrounds of the dark slides and of the dark
--- section slides, the logo, and the footer slots. `publish` fills it.
--- @type table
local deck = {}

--- Answer whether the deck shows the slide number: Quarto turns it off
--- with `slide-number: false`.
--- @param meta table
--- @return boolean
local function shows_number(meta)
  local value = meta['slide-number']
  if value == nil then
    value = meta.slideNumber
  end
  return not (value == false or (value ~= nil and pandoc.utils.stringify(value) == 'false'))
end

--- Answer the duration of a workshop page for the title slide, from the
--- metadata that `workshop/revealjs.lua` writes.
--- @param meta table
--- @return { label: string, value: string }|nil
local function duration(meta)
  if meta['atelier-duration'] == nil then
    return nil
  end
  return {
    label = atelier.ctx.label('kit-ws-duration'),
    value = pandoc.utils.stringify(meta['atelier-duration']),
  }
end

--- Answer whether the right footer slot names `page`, alone or in a list:
--- the slide number shows only there.
--- @param right KitSlot
--- @return boolean
local function right_names_page(right)
  return (right.kind == 'field' and right.value == 'page')
    or (right.kind == 'fields' and pandoc.List(right.value):includes('page'))
end

--- Add the terminal cursor after the title of the title slide, when the
--- deck has a title. The footer
--- resolves the title from `deck.meta`, which keeps the title of the author,
--- and the page title keeps the plain text.
--- @param meta table
local function add_cursor(meta)
  if meta.title == nil then
    return
  end
  if meta.pagetitle == nil then
    meta.pagetitle = pandoc.MetaString(pandoc.utils.stringify(meta.title))
  end
  local title = pandoc.Inlines(meta.title)
  title:insert(pandoc.RawInline('html', '<span class="atelier-cursor" aria-hidden="true"></span>'))
  meta.title = pandoc.MetaInlines(title)
end

--- Add the deck style and the deck script, read the deck state, and write
--- the metadata of the title slide.
--- @param meta table
--- @return table The metadata, with the title slide
local function publish(meta)
  local ctx = atelier.ctx
  local scheme = palette.document_scheme(meta)
  local tokens = palette.tokens(scheme)
  local dark = palette.tokens('dark')
  deck.section_bg = palette.hex(tokens['navbar-bg'], tokens.bg)
  deck.section_dark = palette.tone(tokens['navbar-bg']) == 'dark'
  deck.dark_bg = palette.hex(dark.bg, dark.bg)
  deck.dark_section_bg = palette.hex(dark['navbar-bg'], dark.bg)
  deck.logo = logo.resolve(meta, nil, ctx)
  if deck.logo ~= nil then
    deck.logo_html = logo.images_html(deck.logo, { light = 'kit-logo-light', dark = 'kit-logo-dark' })
  end
  deck.meta = setmetatable({ title = meta.title }, { __index = meta })
  deck.furniture = furniture.read(meta, FURNITURE)
  deck.resolve = furniture.resolver(deck.meta, 'revealjs')
  deck.number = shows_number(meta)
  if deck.number and not right_names_page(deck.furniture.footer.right) then
    ctx.warn(SLIDE_NUMBER_WARNING)
    quarto.doc.include_text('in-header', '<style id="atelier-no-slide-number">.reveal .slide-number { display: none; }</style>')
  end
  quarto.doc.add_html_dependency({
    name = 'kit-deck',
    version = '1.0.0',
    scripts = { { path = atelier.loader.file('deck.js'), afterBody = true } },
  })
  quarto.doc.include_text('in-header', deck_style(scheme, tokens, dark, deck, left_buttons(meta)))
  quarto.doc.include_file('after-body', 'revealjs/motif-guard.html')
  deck.rights = furniture.rights(meta)
  quarto.doc.include_file('after-body', 'revealjs/slide-number.html')
  deck_base.title_slide(meta, {
    kicker = furniture.kicker(meta),
    rights = deck.rights,
    background = 'flat',
    authors = 'full',
    people = atelier.with_places(authors.collect(meta, ctx)),
    logo = deck.logo_html,
    duration = duration(meta),
  }, ctx)
  if palette.terminal_decoration(scheme) then
    quarto.doc.include_file('in-header', 'revealjs/terminal-decoration.html')
    add_cursor(meta)
  end
  return meta
end

--- The class that marks a level-1 heading with content, so `mark_slide`
--- makes it a content slide. `mark_slide` takes it off again.
local CONTENT_CLASS = 'atelier-content-heading'

--- Mark each section heading that has content on its slide, and give the
--- bibliography of a section a slide of its own, with the title of the
--- section. Quarto shrinks the slide that holds `Div#refs`, so the
--- bibliography cannot stay on the section slide.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc
local function arrange_sections(doc)
  local blocks = pandoc.Blocks({})
  local section, on_slide = nil, false
  for _, block in ipairs(doc.blocks) do
    if block.t == 'Header' then
      section = deck_base.is_section(block, SLIDE_LEVEL) and block or nil
      on_slide = true
    elseif section ~= nil and block.t == 'Div' and block.identifier == 'refs' then
      blocks:insert(deck_base.references_after_section(block, section, SLIDE_LEVEL))
      section = nil
    elseif section ~= nil and deck_base.shows_on_slide(block) then
      if on_slide then
        section.classes:insert(CONTENT_CLASS)
      end
      section = nil
    elseif block.t == 'HorizontalRule' then
      on_slide = false
    end
    blocks:insert(block)
  end
  doc.blocks = blocks
  return doc
end

--- Turn a heading into its slide type. A level-1 heading starts a section
--- slide when the slides are deeper: flat, with no number, on the section
--- colour of its scheme, and with the motif, unless content follows it (see
--- `arrange_sections`), which makes it a content slide. A heading with the `dark` class
--- starts a dark slide. Reveal.js paints the background of a slide on its own
--- layer, so each one gets its colour.
--- @param header pandoc.Header
--- @return pandoc.Blocks|pandoc.Header|nil
local function mark_slide(header)
  if header.level > SLIDE_LEVEL then
    return nil
  end
  local dark = header.classes:includes(deck_base.DARK_CLASS)
  deck_base.merge_state(header.attr)
  local content, position = header.classes:find(CONTENT_CLASS)
  if content ~= nil then
    header.classes:remove(position)
  end
  if content == nil and deck_base.is_section(header, SLIDE_LEVEL) then
    if header.attributes['background-color'] == nil then
      header.attributes['background-color'] = dark and deck.dark_section_bg or deck.section_bg
    end
    deck_base.add_state(header.attr, (dark and '' or (SECTION_STATE .. ' ')) .. NO_NUMBER_STATE)
    if not dark and deck.section_dark then
      header.classes:insert(deck_base.DARK_BACKGROUND_CLASS)
    end
    return deck_base.section_slide(header, 0, { background = 'flat', number = { show = false } })
  end
  if dark then
    deck_base.dark_slide(header.attr, { paper = deck.dark_bg })
  end
  return header
end

--- Answer the content of a footer slot: the copyright and the licence as
--- one cut text with its full text as a tooltip, and the other fields from
--- `furniture.resolver`.
--- @param slot table Slot from `slots.furniture`
--- @return pandoc.Inlines
local function resolve_slot(slot)
  if slot.kind == 'field' and slot.value == 'rights' then
    if deck.rights == nil then
      return pandoc.Inlines({})
    end
    local text = pandoc.utils.stringify(deck.rights)
    return pandoc.Inlines({ pandoc.Span(deck.rights, { class = 'atelier-slot-rights', title = text }) })
  end
  return deck.resolve(slot)
end

--- Fill the footer that Quarto adds to the deck, and the footer of a slide,
--- with the three slots in one row. The footer of the author takes the
--- centre slot, and the left and the centre slot show their full text as a
--- tooltip. The text of these slots sits in an `atelier-slot-text` span,
--- the only part of the slot that takes clicks, so the rest of the row
--- lets clicks through to the slide.
--- @param div pandoc.Div
--- @return pandoc.Div|nil
local function fill_footer(div)
  if not div.classes:includes('footer-default') and not div.classes:includes('footer') then
    return nil
  end
  local own = pandoc.utils.blocks_to_inlines(div.content)
  local content = deck_base.footer(deck.furniture, deck.logo_html, { resolve = resolve_slot, own = own, number = deck.number }, atelier.ctx)
  for _, span in ipairs(content) do
    local text = pandoc.utils.stringify(span.content)
    if text ~= '' and span.classes:find_if(function(class) return TOOLTIP_SLOTS[class] end) then
      span.attributes.title = text
      span.content = pandoc.Inlines({ pandoc.Span(span.content, { class = 'atelier-slot-text' }) })
    end
  end
  div.content = pandoc.Blocks({ pandoc.Div(pandoc.Plain(content), { class = 'kit-footer-row' }) })
  if not div.classes:includes('kit-footer') then
    div.classes:insert('kit-footer')
  end
  return div
end

if not quarto.doc.is_format('revealjs') then
  return {}
end

return {
  { Meta = atelier.ctx.guard(publish) },
  { Pandoc = arrange_sections },
  { Header = mark_slide, Div = fill_footer },
}
