--- Atelier - Chrome Options Filter
--- @module "atelier-chrome"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Publish the page options that the chrome scripts read.
--- @description Writes one JSON block into the head of each HTML page. It
--- holds the version from `extensions.atelier.version` and the translated
--- labels: the `language` keys `atelier-<key>`, and the Quarto keys that the
--- scripts need. It also marks the hero images by shape, so the stylesheet
--- can put a wide image below the text and let a landscape image fill its
--- column.

local meta_mod = require(quarto.utils.resolve_path('_vendor/quarto-lua-modules/metadata.lua'):gsub('%.lua$', ''))
local logo = require(quarto.utils.resolve_path('logo.lua'):gsub('%.lua$', ''))
local palette = require(quarto.utils.resolve_path('palette.lua'):gsub('%.lua$', ''))

--- Keys of the labels, without the `atelier-` prefix, in output order.
--- The text comes from the `language` files.
--- @type table<integer, string>
local LABELS = {
  'announcement-info',
  'announcement-warning',
  'announcement-danger',
  'announcement-success',
  'announcement-notice',
  'announcement-region',
  'toc-reading-time',
  'toc-updated',
  'toc-copy-link',
  'toc-link-copied',
  'table-scroll',
  'previous',
  'next',
  'site-banner',
  'listing-filters',
  'page-metadata',
  'home',
  'logo-link',
  'footnote-back',
  'code-window',
  'version',
  'opens-in-new-tab',
}

--- Version of the `site_libs` folder of the fonts, not of one package.
--- Sources: static files of `googlefonts/atkinson-hyperlegible-next`,
--- `googlefonts/atkinson-hyperlegible-next-mono`, and `undercasetype/Fraunces`,
--- and `@fontsource-variable/jetbrains-mono` 5.3.0 on npm.
local FONTS_VERSION = '6.0.0'

--- The dependency entry of one font file.
--- @param file string The file name without the `.woff2` extension
--- @return { name: string, path: string }
local function font_entry(file)
  return { name = file .. '.woff2', path = 'fonts/' .. file .. '.woff2' }
end

--- Font files that `fonts/fonts.css` refers to, relative to this file.
--- @type table<integer, { name: string, path: string }>
local FONT_FILES = {}
for _, file in ipairs({
  'AtkinsonHyperlegibleNext-Regular',
  'AtkinsonHyperlegibleNext-Italic',
  'AtkinsonHyperlegibleNext-Bold',
  'AtkinsonHyperlegibleNext-BoldItalic',
  'AtkinsonHyperlegibleMono-Regular',
  'AtkinsonHyperlegibleMono-Italic',
  'AtkinsonHyperlegibleMono-Bold',
  'Fraunces72ptSuperSoft-SemiBold',
  'Fraunces72ptSuperSoft-Bold',
  'jetbrains-mono-latin-wght-normal',
  'jetbrains-mono-latin-wght-italic',
}) do
  table.insert(FONT_FILES, font_entry(file))
end

--- Read the version from `extensions.atelier.version`.
--- @param meta table The document metadata
--- @return string|nil The version, or nil when it is unset or empty
local function read_version(meta)
  local options = meta_mod.get_extension_config(meta, 'atelier')
  if type(options) ~= 'table' or options.version == nil then
    return nil
  end
  local version = pandoc.utils.stringify(options.version)
  if version == '' then
    return nil
  end
  return version
end

--- Keys that Quarto translates, passed on under their own name.
--- @type table<integer, string>
local QUARTO_KEYS = {
  'toggle-dark-mode',
  'toggle-navigation',
  'search-label',
  'navigation-site-label',
  'toc-title-website',
}

--- Read one `language` value, or an empty string when it is missing.
--- @param language table The `language` table of the document
--- @param key string The full key
--- @return string The text
local function language_text(language, key)
  local value = language[key]
  if type(value) == 'string' then
    return value
  end
  return ''
end

--- Resolve every label from the `language` files and overrides.
--- @return table<string, string> The label text by key
local function resolve_labels()
  local language = quarto.doc.language or {}
  local labels = {}
  for _, key in ipairs(LABELS) do
    labels[key] = language_text(language, 'atelier-' .. key)
  end
  for _, key in ipairs(QUARTO_KEYS) do
    labels[key] = language_text(language, key)
  end
  return labels
end

--- Font files to preload, by font family: the regular and the bold face.
--- A base font takes both, for the body text in the announcement bar and
--- the navbar. A monospace font takes the regular face on every page, for
--- the code, the version pill and the workshop badges that most pages have,
--- and the bold face on a page with code, where the highlighting themes use
--- it for some tokens. JetBrains Mono is one variable file.
--- @type table<string, { regular: string, bold: string|nil }>
local PRELOAD_FACES = {
  ['Atkinson Hyperlegible Next'] = {
    regular = 'AtkinsonHyperlegibleNext-Regular',
    bold = 'AtkinsonHyperlegibleNext-Bold',
  },
  ['Atkinson Hyperlegible Mono'] = {
    regular = 'AtkinsonHyperlegibleMono-Regular',
    bold = 'AtkinsonHyperlegibleMono-Bold',
  },
  ['JetBrains Mono'] = { regular = 'jetbrains-mono-latin-wght-normal' },
}

--- The font files to preload for one colour scheme.
--- @param scheme string `light` or `dark`
--- @param has_code boolean Whether the page has a code block
--- @return table<integer, string> The file names without the `.woff2` extension
local function preload_files(scheme, has_code)
  local fonts = palette.PRESET_FONTS[palette.preset(palette.painted_scheme(scheme))] or {}
  local files = {}
  local base = not palette.brand_sets_font(scheme, 'base') and PRELOAD_FACES[fonts.base]
  if base then
    table.insert(files, base.regular)
    if base.bold then
      table.insert(files, base.bold)
    end
  end
  local monospace = not palette.brand_sets_font(scheme, 'monospace', true) and PRELOAD_FACES[fonts.monospace]
  if monospace then
    table.insert(files, monospace.regular)
    if has_code and monospace.bold then
      table.insert(files, monospace.bold)
    end
  end
  return files
end

--- Preload links for the base and monospace fonts of the preset of each
--- colour scheme, unless the brand sets that font for the scheme. A face that
--- arrives after the first paint moves the text that uses it: the
--- announcement text can wrap at another place, which changes the height of
--- the header, and the glyphs of a code line move inside the line.
--- Quarto writes the path of a dependency stylesheet relative to each page,
--- and its `rel` attribute is replaced by the `rel` of `attribs`.
--- @param has_code boolean Whether the page has a code block
--- @return table<integer, table> The `stylesheets` entries of the preloads
local function preload_stylesheets(has_code)
  local entries = {}
  local seen = {}
  for _, scheme in ipairs({ 'light', 'dark' }) do
    for _, file in ipairs(preload_files(scheme, has_code)) do
      if not seen[file] then
        seen[file] = true
        local entry = font_entry(file)
        entry.attribs = { rel = 'preload', as = 'font', type = 'font/woff2', crossorigin = '' }
        table.insert(entries, entry)
      end
    end
  end
  return entries
end

--- Add the font stylesheet and the font files that the presets use.
--- @param stylesheets table<integer, table> Entries to write before `fonts/fonts.css`
--- @return nil
local function add_fonts(stylesheets)
  table.insert(stylesheets, 'fonts/fonts.css')
  quarto.doc.add_html_dependency({
    name = 'atelier-fonts',
    version = FONTS_VERSION,
    stylesheets = stylesheets,
    resources = FONT_FILES,
  })
end

--- Whether a document has a code block.
--- @param doc table The document
--- @return boolean
local function has_code_block(doc)
  local found = false
  doc.blocks:walk({
    CodeBlock = function()
      found = true
    end,
  })
  return found
end

--- Add the options block and the fonts to the head.
--- @param doc table The document
--- @return nil
local function publish_options(doc)
  local meta = doc.meta
  if quarto.doc.is_format('revealjs') then
    add_fonts({})
    return nil
  end
  if not quarto.doc.is_format('html') then
    return nil
  end
  -- Every page ships the font files of all presets, because a project can also set the preset in its own Sass, which Lua cannot read. The browser downloads a face only when a stylesheet names it or a preload link asks for it.
  add_fonts(preload_stylesheets(has_code_block(doc)))
  local options = { labels = resolve_labels(), version = read_version(meta), title = logo.site_title() }
  -- With a light and a dark logo, Quarto drops `logo-alt` and writes `alt=""`
  -- on both images. The options carry each logo with its `logo-alt` for
  -- `a11y-fixes.html`.
  -- Upstream: https://github.com/quarto-dev/quarto-cli/issues/15165
  -- Remove when: the minimum Quarto version includes the fix.
  local logos = {}
  for _, found in ipairs(logo.site_logos()) do
    local alt = found.light.alt ~= '' and found.light.alt or found.dark.alt
    if alt ~= '' then
      logos[#logos + 1] = { light = found.light.path, dark = found.dark.path, alt = alt }
    end
  end
  if #logos > 0 then
    options.logos = logos
  end
  -- Escape every `<`, so the text cannot open a comment or a tag inside the script.
  local json = quarto.json.encode(options):gsub('<', '\\u003c')
  quarto.doc.include_text(
    'in-header',
    '<script type="application/json" id="atelier-options">' .. json .. '</script>'
  )
  return nil
end

--- Read the line spec of a block as Code Window reads it.
--- `code-window-lines` comes first. `code-line-numbers` is used when it holds
--- a line spec and not `true` or `false`.
--- @param block table The code block
--- @return string|nil The line spec, or nil when the block has none
local function read_line_spec(block)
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

--- Copy the line spec of a block to `atelier-highlight`.
--- Quarto documents line highlighting for Reveal.js only, so in HTML it keeps
--- just the `number-lines` class. The code-blocks script marks the lines.
--- @param block table The code block
--- @return table|nil The block with the attribute, or nil when it has no line spec
local function copy_line_spec(block)
  if not quarto.doc.is_format('html') or quarto.doc.is_format('revealjs') then
    return nil
  end
  local spec = read_line_spec(block)
  if spec == nil then
    return nil
  end
  block.attributes['atelier-highlight'] = spec
  return block
end

--- The width-to-height ratio from which a hero image counts as wide and goes
--- below the text. A social card is about 1.9, a 16:9 screenshot about 1.78.
--- @type number
local WIDE_RATIO = 1.7

--- The width-to-height ratio from which a hero image beside the text counts
--- as landscape and fills its column. A 16:10 screenshot is 1.6.
--- @type number
local LANDSCAPE_RATIO = 1.25

--- Read a size attribute in pixels, such as `600` or `600px`.
--- @param value string|nil
--- @return number|nil The size, or nil for a missing or relative size
local function pixels(value)
  if value == nil then
    return nil
  end
  return tonumber((value:gsub('px$', '')))
end

--- Answer the width-to-height ratio of an image from its `width` and `height`.
--- @param image table The image
--- @return number|nil The ratio, or nil when a size is missing or relative
local function image_ratio(image)
  local width = pixels(image.attributes['width'])
  local height = pixels(image.attributes['height'])
  if width == nil or height == nil or height <= 0 then
    return nil
  end
  return width / height
end

--- Answer the shape of a hero image: `wide`, `landscape`, or nil for any
--- other image.
--- @param image table The image
--- @return string|nil
local function hero_shape(image)
  local ratio = image_ratio(image)
  if ratio == nil or ratio < LANDSCAPE_RATIO then
    return nil
  end
  return ratio >= WIDE_RATIO and 'wide' or 'landscape'
end

--- Mark each wide or landscape image of a hero figure with
--- `atelier-<shape>-image`, and a hero with a wide image with
--- `atelier-wide-figure`.
--- @param div table The div
--- @return table|nil The hero, or nil when the div is not a hero
local function mark_hero_images(div)
  if not quarto.doc.is_format('html') or quarto.doc.is_format('revealjs') or not div.classes:includes('atelier-hero') then
    return nil
  end
  local wide = false
  for index, block in ipairs(div.content) do
    if block.t == 'Div' and block.classes:includes('atelier-hero-figure') then
      div.content[index] = block:walk({
        Image = function(image)
          local shape = hero_shape(image)
          if shape == nil then
            return nil
          end
          wide = wide or shape == 'wide'
          image.classes:insert('atelier-' .. shape .. '-image')
          return image
        end,
      })
    end
  end
  if wide then
    div.classes:insert('atelier-wide-figure')
  end
  return div
end

return {
  { Pandoc = publish_options, CodeBlock = copy_line_spec, Div = mark_hero_images },
}
