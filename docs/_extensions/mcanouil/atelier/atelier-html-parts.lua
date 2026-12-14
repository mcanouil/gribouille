--- Atelier - HTML Page Parts Filter
--- @module "atelier-html-parts"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Wire the common HTML page parts into Atelier.
--- @description Writes the `kit-title-block` metadata that
--- `common/html/title-block.html` reads: the kicker and the rule of
--- `extensions.atelier.title-block`, the corner motif of the preset, the logo
--- row, the authors of `common/lua/authors.lua`, and the DOI.
--- Adds the code window script and, outside a workshop page, the contents
--- card script to an HTML page, and copies the line spec of a code block to
--- `data-kit-highlight`. `atelier-a11y.lua` writes the `#kit-labels` element
--- that both scripts read.
---
--- A page that sets `title-block-banner` to a colour or an image keeps it as
--- the background of its title block; `true` keeps the ground gradient of the
--- preset.
--- A page with `title-block-style: none` gets the plain title block of
--- Pandoc, as in Quarto.
---
--- Options under `extensions.atelier.title-block`:
--- - `kicker`: text above the title.
--- - `rule`: `gilded` (default), `plain` or `none`.

local atelier = require(quarto.utils.resolve_path('kit.lua'):gsub('%.lua$', ''))
local site = require(quarto.utils.resolve_path('logo.lua'):gsub('%.lua$', ''))
local palette = require(quarto.utils.resolve_path('palette.lua'):gsub('%.lua$', ''))
local motifs = require(quarto.utils.resolve_path('motifs.lua'):gsub('%.lua$', ''))
local core = require(quarto.utils.resolve_path('workshop/core.lua'):gsub('%.lua$', ''))

local ctx = atelier.ctx
local authors = atelier.loader.common('authors')
local logo = atelier.loader.common('logo')
local common_motifs = atelier.loader.common('motifs')
local data_uri = atelier.loader.common('data-uri')
local str = atelier.loader.vendor('string')

--- @type table<string, boolean> Values of the `rule` option.
local RULES = { plain = true, gilded = true, none = true }

--- Answer whether the format is an HTML page, not a Reveal.js deck.
--- @return boolean
local function is_page()
  return quarto.doc.is_format('html') and not quarto.doc.is_format('revealjs')
end

--- Answer the settings of the title block from `extensions.atelier.title-block`.
--- @param meta pandoc.Meta
--- @return { kicker: string|nil, rule: string }
local function title_settings(meta)
  local options = meta.extensions and meta.extensions.atelier or {}
  local title = options['title-block'] or {}
  local rule = str.to_string(title.rule) or 'gilded'
  if not RULES[rule] then
    ctx.stop(string.format('extensions.atelier.title-block.rule "%s" is not valid; use plain, gilded or none.', rule))
  end
  return { kicker = str.to_string(title.kicker), rule = rule }
end

--- Answer the corner motif of the page: the motif of the preset of each
--- colour scheme, one SVG when both schemes use the same motif.
--- @return string HTML
local function motif_html()
  local light, dark = motifs.name(palette.preset('light')), motifs.name(palette.preset('dark'))
  if light == dark then
    return common_motifs.svg(light, {}, ctx)
  end
  return common_motifs.svg(light, { suffix = 'light', class = 'light-content' }, ctx)
    .. common_motifs.svg(dark, { suffix = 'dark', class = 'dark-content' }, ctx)
end

--- Answer the logo row above the title. It holds the logo of a standalone
--- document, and `html/scripts/a11y-fixes.html` moves the floating colour
--- scheme toggle into it. A website carries its logo in the navbar or the
--- sidebar, so its row starts empty.
--- @param meta pandoc.Meta
--- @return string HTML
local function tools_html(meta)
  local images = ''
  if not site.in_website() then
    local resolved = logo.resolve(meta, nil, ctx)
    if resolved ~= nil then
      images = '<div class="atelier-title-logo">' .. logo.images_html(resolved, { light = 'light-content', dark = 'dark-content' })
        .. '</div>'
    end
  end
  return '<div class="atelier-title-tools">' .. images .. '</div>'
end

--- Answer the author display, with each photo as a file next to the page,
--- under the author label of the page (`Instructors` on a workshop page), or
--- nil when the page has no author.
--- @param meta pandoc.Meta
--- @return string|nil HTML
local function authors_html(meta)
  local list = authors.collect(meta, ctx)
  if #list == 0 then
    return nil
  end
  for _, author in ipairs(list) do
    local path = atelier.photo_path(author)
    if path ~= nil then
      quarto.doc.add_resource(path)
    end
    author.photo = path
  end
  local heading = str.to_string(meta.labels and meta.labels.authors) or ''
  return '<div class="kit-meta-group" role="group" aria-labelledby="kit-meta-authors">'
    .. '<div class="quarto-title-meta-heading" id="kit-meta-authors">' .. str.escape_html(heading) .. '</div>'
    .. authors.html(list, { photos = true, marks = true, grouped = true }, ctx) .. '</div>'
end

--- Answer the text colour, black or white, with the higher contrast on a
--- banner colour, or nil when the value is not a colour.
--- @param background string
--- @return string|nil
local function text_on(background)
  local fill = palette.parse(background)
  if fill == nil then
    return nil
  end
  local black, white = palette.parse('#000000'), palette.parse('#ffffff')
  return palette.ratio(fill, black) >= palette.ratio(fill, white) and '#000000' or '#ffffff'
end

--- Answer a CSS value of the banner options, and stop on a value that could
--- end the style rule.
--- @param key string
--- @param value string
--- @return string
local function css_value(key, value)
  if value:find('[;{}<>"\\]') then
    ctx.stop(string.format('%s "%s" is not valid; use a colour or the path of an image.', key, value))
  end
  return value
end

--- Answer the image of a banner as the page links it, or nil when the value
--- is no image: a web address as it is, or a file next to the document, or
--- under the project directory for a path that starts with `/`. A file is
--- added as a resource of the page.
--- @param value string
--- @return string|nil
local function banner_image(value)
  if value:match('^https?://') then
    return value
  end
  local path = data_uri.from_document(value)
  local link = value
  if value:sub(1, 1) == '/' and quarto.project.directory ~= nil then
    path = pandoc.path.join({ quarto.project.directory, value:sub(2) })
    link = pandoc.path.make_relative(path, pandoc.path.directory(quarto.doc.input_file or path), true)
  end
  local file = io.open(path, 'r')
  if file == nil then
    return nil
  end
  file:close()
  quarto.doc.add_resource(link)
  return link
end

--- Add the style of a banner that the page sets to a colour or an image.
--- Quarto writes its own banner style for `.quarto-title-banner`, an element
--- that the shared title block does not have. A banner text colour that is
--- no colour, such as Quarto's `body`, is left out with a warning.
--- @param meta pandoc.Meta
local function add_banner_style(meta)
  local banner = meta['title-block-banner']
  if banner == nil or pandoc.utils.type(banner) == 'boolean' then
    return
  end
  local value = str.to_string(banner)
  if value == nil or value == 'true' or value == 'false' then
    return
  end
  value = css_value('title-block-banner', value)
  local text = str.to_string(meta['title-block-banner-color'])
  if text ~= nil and palette.parse(text) == nil then
    ctx.warn('title-block-banner-color "' .. text .. '" is not a colour, so the banner text keeps its colour. Use a colour such as "#ffffff".')
    text = nil
  end
  local rules = {}
  local image = palette.parse(value) == nil and banner_image(value) or nil
  if image ~= nil then
    rules[#rules + 1] = 'background-image: url("' .. image .. '"); background-size: cover; background-position: center;'
  elseif palette.parse(value) ~= nil then
    rules[#rules + 1] = 'background-color: ' .. value .. '; background-image: none;'
    text = text or text_on(value)
  else
    ctx.warn('title-block-banner "' .. value .. '" is neither a colour nor an image file, so the banner keeps the ground of the preset.')
  end
  if text ~= nil then
    text = css_value('title-block-banner-color', text)
    rules[#rules + 1] = string.format(
      'color: %s; --kit-on-ground-text: %s; --kit-on-ground-title: %s; --kit-on-ground-accent: %s;',
      text, text, text, text
    )
  end
  if #rules == 0 then
    return
  end
  quarto.doc.include_text(
    'in-header',
    '<style>#title-block-header.kit-title-block.kit-title-banner { ' .. table.concat(rules, ' ') .. ' }</style>'
  )
end

--- Write the `kit-title-block` metadata and the banner style.
--- @param meta pandoc.Meta
local function write_title_block(meta)
  local settings = title_settings(meta)
  local block = {
    motif = pandoc.MetaBlocks({ pandoc.RawBlock('html', motif_html()) }),
    logo = pandoc.MetaBlocks({ pandoc.RawBlock('html', tools_html(meta)) }),
    photos = true,
    region = meta.title ~= nil and (site.in_website() or meta.book ~= nil),
    ['has-meta'] = meta.date ~= nil or meta['date-modified'] ~= nil or meta.doi ~= nil,
  }
  if settings.kicker ~= nil then
    block.kicker = pandoc.MetaInlines({ pandoc.Str(settings.kicker) })
  end
  if settings.rule ~= 'none' then
    block.rule = settings.rule
  end
  if meta.doi ~= nil then
    block.doi = pandoc.utils.stringify(meta.doi)
  end
  local byline = authors_html(meta)
  if byline ~= nil then
    block.authors = pandoc.MetaBlocks({ pandoc.RawBlock('html', byline) })
  end
  meta['kit-title-block'] = block
  add_banner_style(meta)
end

--- Answer whether the page turns the title block off with
--- `title-block-style: none` (or `false`).
--- @param meta pandoc.Meta
--- @return boolean
local function title_block_off(meta)
  local style = meta['title-block-style']
  return style == false or str.to_string(style) == 'none' or str.to_string(style) == 'false'
end

--- Write the `kit-title-block` metadata, unless the page has
--- `title-block-style: none`, and add the page scripts.
--- @param meta pandoc.Meta
--- @return pandoc.Meta|nil
local function on_meta(meta)
  if not is_page() then
    return nil
  end
  if not title_block_off(meta) then
    write_title_block(meta)
  end
  quarto.doc.include_file('after-body', quarto.utils.resolve_path('common/html/code-blocks.html'))
  if core.read_mode(meta, quarto.doc.input_file or '', true) ~= core.MODE_WORKSHOP then
    quarto.doc.include_file('after-body', quarto.utils.resolve_path('common/html/toc-card.html'))
  end
  return meta
end

--- Answer the line spec of a code block as Code Window reads it:
--- `code-window-lines` first, then `code-line-numbers` when it holds a line
--- spec and not `true` or `false`.
--- @param block pandoc.CodeBlock
--- @return string|nil
local function line_spec(block)
  local spec = block.attributes['code-window-lines']
  if spec ~= nil and spec ~= '' then
    return spec
  end
  spec = block.attributes['code-line-numbers']
  if spec == nil or spec == '' or spec == 'true' or spec == 'false' then
    return nil
  end
  return spec
end

--- Copy the line spec of a code block to `data-kit-highlight`. Quarto
--- highlights lines in Reveal.js only, so `common/html/code-blocks.html`
--- marks them in an HTML page.
--- @param block pandoc.CodeBlock
--- @return pandoc.CodeBlock|nil
local function on_code_block(block)
  if not is_page() then
    return nil
  end
  local spec = line_spec(block)
  if spec == nil then
    return nil
  end
  block.attributes['data-kit-highlight'] = spec
  return block
end

return {
  { Meta = ctx.guard(on_meta), CodeBlock = on_code_block },
}
