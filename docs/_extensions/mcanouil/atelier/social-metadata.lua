--- Atelier - Social Metadata Filter
--- @module "social-metadata"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Emit the head tags Quarto's website machinery leaves out.
--- @description Quarto's `website.open-graph` covers title, description,
--- image, image dimensions, image alt, locale, and site name, and
--- `website.twitter-card` covers the Twitter equivalents. Neither emits
--- `og:type` or `og:url`, `<meta name="description">` needs the pandoc
--- `description-meta` variable that Quarto never populates, and the icon and
--- manifest links beyond `rel="icon"` have no configuration key. This filter
--- fills those gaps and nothing else. The canonical link is Quarto's own
--- `canonical-url`, which the format turns on.

local EXTENSION_NAME = 'atelier'

local atelier = require(quarto.utils.resolve_path('kit.lua'):gsub('%.lua$', ''))
local ctx = atelier.ctx
local str = atelier.loader.vendor('string')
local meta_mod = atelier.loader.vendor('metadata')
local palette = require(quarto.utils.resolve_path('palette.lua'):gsub('%.lua$', ''))

--- Link tags built from the configured paths, in head order.
--- `option` names the `extensions.atelier` key that supplies the `href`;
--- A `typed` link takes its `type` from the file name, and `sizes` is emitted
--- only when present.
--- @type table<integer, { option: string, rel: string, typed: boolean?, sizes: string? }>
local ICON_LINKS = {
  { option = 'icon', rel = 'icon', typed = true },
  { option = 'apple-touch-icon', rel = 'apple-touch-icon', sizes = '180x180' },
  { option = 'manifest', rel = 'manifest' },
}

--- @type table<string, { mime: string }> Image kinds of the core, by extension.
local IMAGE_KINDS = atelier.loader.common('data-uri').KINDS

--- Answer the media type of an icon from its file extension, or nil for any
--- other file, which the browser reads to tell.
--- @param href string
--- @return string|nil
local function icon_type(href)
  local extension = (href:match('%.(%w+)$') or ''):lower()
  if extension == 'ico' then
    return 'image/x-icon'
  end
  return (IMAGE_KINDS[extension] or {}).mime
end

--- Colour schemes carrying a `theme-color` tag, in head order.
--- @type string[]
local THEME_COLOUR_SCHEMES = { 'light', 'dark' }

--- Name of the page Quarto renders for missing paths. It is served from any
--- URL depth, so it must not claim a URL of its own.
--- @type string
local NOT_FOUND_FILE = '404.html'

--- Name of a directory index, served from its directory rather than from the
--- file itself.
--- @type string
local INDEX_FILE = 'index.html'

--- The output file, relative to the project root, with forward slashes.
--- Taken from the output rather than from the input, so a page setting
--- `output-file` gets the URL it is actually served from, which is the one
--- Quarto builds the canonical link out of. Quarto reports that page's
--- output as an absolute path, so it is made relative here.
--- @return string|nil The relative path, or nil when it cannot be resolved
local function project_relative_output()
  local output = quarto.doc.project_output_file()
  if not output then
    return nil
  end
  local project = quarto.project.directory
  if project and pandoc.path.is_absolute(output) then
    output = pandoc.path.make_relative(output, project)
  end
  if pandoc.path.is_absolute(output) then
    return nil
  end
  return (output:gsub('\\', '/'))
end

--- Whether the page is the project's 404 page.
--- @param relative_output string The output path relative to the project root
--- @return boolean
local function is_not_found_page(relative_output)
  return relative_output == NOT_FOUND_FILE
end

--- The page path as the site serves it, relative to the site root.
--- Matches the URL Quarto's own `canonical-url` builds: a directory index is
--- served from its directory rather than from `index.html`, so `index.html`
--- maps to the site root and `<directory>/index.html` to `<directory>/`.
--- @param relative_output string The output path relative to the project root
--- @return string The served path, empty at the site root
local function served_path(relative_output)
  if relative_output == INDEX_FILE then
    return ''
  end
  local directory = relative_output:match('^(.*)/' .. INDEX_FILE .. '$')
  if directory then
    return directory .. '/'
  end
  return relative_output
end

--- Build the `og:url` for the page.
--- Uses `extensions.atelier.site-url` when it is set, and else `website.site-url`
--- from the project metadata, because Quarto keeps the `website` block out of
--- the metadata of a filter. Both give the URL that Quarto builds the canonical
--- link from.
--- @param meta table The document metadata
--- @param relative_output string The output path relative to the project root
--- @return string|nil The absolute URL, or nil when no `site-url` is set
local function page_url(meta, relative_output)
  local site_url = meta_mod.get_metadata_value(meta, EXTENSION_NAME, 'site-url')
  if str.is_empty(site_url) then
    local project = meta_mod.get_project_metadata()
    local website = project and project.website
    site_url = type(website) == 'table' and website['site-url'] or nil
  end
  if str.is_empty(site_url) then
    return nil
  end
  return (site_url:gsub('/+$', '')) .. '/' .. served_path(relative_output)
end

--- Render one `<link>` tag.
--- The `href` is written exactly as configured, relative to the site root.
--- Quarto's website resource resolver rewrites every `link[href]` it finds in
--- the rendered page, prefixing the page's own offset to the project root, so
--- adding one here too would double it on any page below the root. The 404
--- page is rewritten to a site-absolute path by the same pass.
--- @param link table<string, string> One entry of `ICON_LINKS`
--- @param href string The configured path, relative to the site root
--- @return string
local function link_tag(link, href)
  local attributes = { string.format('rel="%s"', link.rel) }
  local media = link.typed and icon_type(href)
  if media then
    table.insert(attributes, string.format('type="%s"', media))
  end
  if link.sizes then
    table.insert(attributes, string.format('sizes="%s"', link.sizes))
  end
  table.insert(attributes, string.format('href="%s"', str.escape_attribute(href)))
  return '<link ' .. table.concat(attributes, ' ') .. '>'
end

--- Give pandoc a `description-meta` so it emits `<meta name="description">`.
--- Falls back to `subtitle`, which most pages carry; `description` wins when
--- both are set. Left alone when the document sets it itself.
--- @param meta table The document metadata, modified in place
--- @return nil
local function set_description_meta(meta)
  if meta['description-meta'] then
    return
  end
  local source = meta.description or meta.subtitle
  if source then
    meta['description-meta'] = pandoc.MetaString(str.stringify(source))
  end
end

--- Collect the icon and manifest link tags for the page.
--- @param config table|nil The `extensions.atelier` configuration table
--- @return table<integer, string>
local function icon_tags(config)
  local tags = {}
  if not config then
    return tags
  end
  for _, link in ipairs(ICON_LINKS) do
    local href = config[link.option] and str.stringify(config[link.option])
    if not str.is_empty(href) then
      table.insert(tags, link_tag(link, href))
    end
  end
  return tags
end

--- The browser UI tint for one colour scheme.
--- A configured value wins per scheme. Otherwise the tint is the background
--- that the page of that scheme is painted with. A preset that pins the page
--- dark paints both schemes with the dark bundle.
--- @param config table|nil The `extensions.atelier` configuration table
--- @param scheme string The colour scheme, `light` or `dark`
--- @return string|nil The colour, or nil when no source supplies one
local function theme_colour(config, scheme)
  local colours = config and config['theme-color']
  local configured = colours and colours[scheme] and str.stringify(colours[scheme])
  if not str.is_empty(configured) then
    return configured
  end
  return palette.page_background(palette.painted_scheme(scheme))
end

--- Collect the `theme-color` tags for the page. A Reveal.js deck has one
--- scheme, so it gets one tag, with no media query.
--- @param config table|nil The `extensions.atelier` configuration table
--- @param meta table The document metadata
--- @return table<integer, string>
local function theme_colour_tags(config, meta)
  local deck = quarto.doc.is_format('revealjs')
  local schemes = deck and { palette.document_scheme(meta) } or THEME_COLOUR_SCHEMES
  local tags = {}
  for _, scheme in ipairs(schemes) do
    local colour = theme_colour(config, scheme)
    if not str.is_empty(colour) then
      local media = deck and '' or string.format(' media="(prefers-color-scheme: %s)"', scheme)
      table.insert(
        tags,
        string.format('<meta name="theme-color" content="%s"%s>', str.escape_attribute(colour), media)
      )
    end
  end
  return tags
end

--- @param meta table The document metadata
--- @return table|nil
local function social_metadata(meta)
  if not quarto.doc.is_format('html:js') then
    return nil
  end

  set_description_meta(meta)

  local relative_output = project_relative_output()
  if not relative_output then
    ctx.warn('No project context; skipping the social metadata head tags.')
    return meta
  end

  local config = meta_mod.get_extension_config(meta, EXTENSION_NAME)
  -- Quarto's website.open-graph does not emit og:type, so this filter adds it.
  -- Upstream: https://github.com/quarto-dev/quarto-cli/issues/14306
  -- Remove when: the minimum Quarto version includes the fix.
  local tags = { '<meta property="og:type" content="website">' }

  if not is_not_found_page(relative_output) then
    local url = page_url(meta, relative_output)
    if url then
      table.insert(
        tags,
        string.format('<meta property="og:url" content="%s">', str.escape_attribute(url))
      )
    end
  end

  for _, tag in ipairs(theme_colour_tags(config, meta)) do
    table.insert(tags, tag)
  end

  for _, tag in ipairs(icon_tags(config)) do
    table.insert(tags, tag)
  end

  quarto.doc.include_text('in-header', table.concat(tags, '\n'))

  return meta
end

return {
  { Meta = social_metadata }
}
