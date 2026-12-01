--- Atelier - Logo
--- @module "logo"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Find the logo of a document, for every Atelier format.
--- @description A logo has a light image, a dark image and an alt text. The
--- logo of a document comes from the `logo` of the front matter, or else
--- from the `medium`, `small` or `large` logo of the brand. The logo of a website is
--- the logo of its navbar or of its sidebar, with `logo-alt`. A source with
--- one image gives that image for light and dark surfaces.

--- Load a module from a path relative to this file, so the module works for
--- a filter in any folder.
--- @param path string The path of the module, from the folder of this file
--- @return table
local function load_relative(path)
  local name = path:gsub('%.lua$', '')
  if not (debug and debug.getinfo) then
    return require(name)
  end
  local dir = debug.getinfo(1, 'S').source:sub(2):match('(.*[/\\])') or ''
  return require(dir .. name)
end

local meta_mod = load_relative('_vendor/quarto-lua-modules/metadata.lua')
local str = load_relative('_vendor/quarto-lua-modules/string.lua')
local log = load_relative('_vendor/quarto-lua-modules/logging.lua')

--- @type string
local EXTENSION_NAME = 'atelier'

--- The names of the sizes of a brand logo.
--- @type string[]
local BRAND_SIZES = { 'small', 'medium', 'large' }
local IS_BRAND_SIZE = { small = true, medium = true, large = true }

local M = {}

--- Answer the text of a metadata value, or nil when it is empty.
--- @param value any
--- @return string|nil
local function text(value)
  if value == nil then
    return nil
  end
  local result = type(value) == 'string' and value or pandoc.utils.stringify(value)
  return result ~= '' and result or nil
end

--- The project metadata that Quarto writes for the render, read once. It holds
--- the metadata of the document as the YAML gives it, with no Markdown
--- parsing, so a path keeps its `--` and its `"`.
--- @type table|false|nil
local raw_cache = meta_mod.get_project_metadata() or false

--- Answer the `logo` of the document as the YAML gives it. The metadata that a
--- filter gets has been through smart typography, which turns `--` into an en
--- dash and `"` into curly quotes in a path. A render with no project
--- metadata, such as Quarto 2, gives the metadata of the filter.
--- @param meta table The document metadata
--- @return any
local function raw_logo(meta)
  if raw_cache and raw_cache.logo ~= nil then
    return raw_cache.logo
  end
  return meta.logo
end

--- Answer the path and the alt text of one image of a logo source: a path,
--- or a map with `path` and `alt`.
--- @param value any
--- @return string|nil path
--- @return string|nil alt
local function image(value)
  if value == nil then
    return nil, nil
  end
  if pandoc.utils.type(value) == 'table' and value.path ~= nil then
    return text(value.path), text(value.alt)
  end
  return text(value), nil
end

--- Answer the logo of a source in the `logo` shape: a path, or a map with
--- `light`, `dark` and `alt`, where each image is a path or a map with
--- `path` and `alt`.
--- @param value any
--- @param alt string|nil The alt text of the source, such as `logo-alt`
--- @return table|nil
local function from_source(value, alt)
  if value == nil then
    return nil
  end
  local light, light_alt, dark, dark_alt
  if pandoc.utils.type(value) == 'table' and (value.light ~= nil or value.dark ~= nil) then
    light, light_alt = image(value.light)
    dark, dark_alt = image(value.dark)
    alt = text(value.alt) or alt
  else
    light, light_alt = image(value)
  end
  light = light or dark
  dark = dark or light
  if light == nil then
    return nil
  end
  local shared = alt or light_alt or dark_alt or ''
  return {
    light = { path = light, alt = light_alt or shared },
    dark = { path = dark, alt = dark_alt or shared },
  }
end

--- Answer a brand logo path relative to the output file of the document.
--- Quarto gives a brand logo path relative to the project root, and does not
--- rewrite the raw HTML of the logo, so in a page in a subfolder the path
--- climbs from the folder of the output file. A URL, an absolute path and a
--- Typst document keep the path.
--- @param path string The path that the brand gives
--- @return string
local function relative_to_output(path)
  if
    path:match('^%a[%w+.-]*:')
    or pandoc.path.is_absolute(path)
    or not quarto.doc.is_format('html:js')
  then
    return path
  end
  local output = quarto.doc.project_output_file()
  local root = quarto.project.directory
  if output == nil or root == nil then
    return path
  end
  if pandoc.path.is_absolute(output) then
    output = pandoc.path.make_relative(output, root)
  end
  if pandoc.path.is_absolute(output) then
    return path
  end
  local folder = pandoc.path.directory(output)
  if folder == '' or folder == '.' then
    return path
  end
  local up = {}
  for _ in folder:gmatch('[^/\\]+') do
    up[#up + 1] = '..'
  end
  return table.concat(up, '/') .. '/' .. path:gsub('^%./', '')
end

--- Answer the logo of the brand, from the first of the sizes that it has:
--- `medium`, then `small`, then `large` by default.
--- @param sizes string[]|nil The sizes to try, in order
--- @return table|nil
local function from_brand(sizes)
  if quarto.brand == nil or quarto.brand.get_logo == nil then
    return nil
  end
  for _, size in ipairs(sizes or { 'medium', 'small', 'large' }) do
    local light = quarto.brand.get_logo('light', size)
    local dark = quarto.brand.get_logo('dark', size)
    if light ~= nil or dark ~= nil then
      return from_source({
        light = light and { path = relative_to_output(light.path), alt = light.alt },
        dark = dark and { path = relative_to_output(dark.path), alt = dark.alt },
      }, nil)
    end
  end
  return nil
end

--- The `website` map of the project, read once per render: false when the
--- document is not in a website.
--- @type table|false|nil
local website_cache

--- Answer the `website` map of the project. A filter does not get `website`
--- in the document metadata, so it comes from the project metadata that
--- Quarto writes for the render, merged with the profiles.
--- @return table|nil
local function project_website()
  if website_cache == nil then
    website_cache = raw_cache and raw_cache.website or false
  end
  return website_cache or nil
end

--- Answer true when the document belongs to a website.
--- @return boolean
function M.in_website()
  return project_website() ~= nil
end

--- Answer the `title` of the website, or nil outside a website or when it is
--- empty.
--- @return string|nil
function M.site_title()
  local website = project_website()
  return website and text(website.title) or nil
end

--- Answer a path without its leading `./`, `../` or `/`, to compare two
--- spellings of one path, such as a path from the project root and a brand
--- path from `relative_to_output`.
--- @param path string
--- @return string
local function bare(path)
  return (path:gsub('^[./\\]+', ''))
end

--- Give a logo the alt text of the brand logo that has the same image.
--- With a size name such as `medium`, Quarto writes the paths of the brand
--- logo into the project metadata and drops the alt text, which a brand can
--- set on the dark image alone.
--- @param found table A logo of `from_source`
--- @return table
local function with_brand_alt(found)
  if found.light.alt ~= '' or found.dark.alt ~= '' then
    return found
  end
  for _, size in ipairs(BRAND_SIZES) do
    local brand = from_brand({ size })
    if brand ~= nil and bare(brand.light.path) == bare(found.light.path) then
      return { light = { path = found.light.path, alt = brand.light.alt }, dark = { path = found.dark.path, alt = brand.dark.alt } }
    end
  end
  return found
end

--- Answer every logo of a website: the logo of the navbar, then the logo
--- of each sidebar (`website.sidebar` is one sidebar or a list), each with
--- its `logo-alt`. Paths are as the project metadata gives them.
--- @return { light: { path: string, alt: string }, dark: { path: string, alt: string } }[]
function M.site_logos()
  local website = project_website()
  local logos = {}
  if website == nil then
    return logos
  end
  -- A navbar or a sidebar can be `false`, which has no logo.
  local add = function(source)
    if type(source) ~= 'table' then
      return
    end
    local found = from_source(source.logo, text(source['logo-alt']))
    if found ~= nil then
      logos[#logos + 1] = with_brand_alt(found)
    end
  end
  add(website.navbar)
  local sidebars = website.sidebar
  if type(sidebars) == 'table' and sidebars.logo == nil and #sidebars > 0 then
    for _, sidebar in ipairs(sidebars) do
      add(sidebar)
    end
  else
    add(sidebars)
  end
  return logos
end

--- Answer the logo of the document: the front-matter `logo`, or else the
--- logo of the brand. As in Quarto, `logo: false` means no logo, and a
--- `logo` that names a brand logo (a size such as `medium`, or a key of
--- `logo.images`) gives that brand logo, before it counts as a path.
--- @param meta table The document metadata
--- @return { light: { path: string, alt: string }, dark: { path: string, alt: string } }|nil
function M.resolve(meta)
  local logo = raw_logo(meta)
  if logo == false then
    return nil
  end
  local name = logo ~= nil and pandoc.utils.type(logo) ~= 'table' and text(logo)
  if name then
    local named = from_brand({ name })
    if named ~= nil then
      return named
    end
    if IS_BRAND_SIZE[name] then
      log.log_warning(
        EXTENSION_NAME,
        'The logo "' .. name .. '" names a size of the brand logo, but the brand has no logo of that size.'
          .. ' Add a `_brand.yml` with `logo: ' .. name .. ':`, or give a path.'
      )
      return nil
    end
  end
  return from_source(logo, nil) or from_brand()
end

--- Answer the light and the dark image of a logo as HTML, each with its
--- alt text and its class.
--- @param resolved table The logo of `M.resolve`
--- @param light_class string The class of the light image
--- @param dark_class string The class of the dark image
--- @return string
function M.images_html(resolved, light_class, dark_class)
  local image = function(entry, class)
    return string.format(
      '<img class="%s" src="%s" alt="%s">',
      class,
      str.escape_attribute(entry.path),
      str.escape_attribute(entry.alt)
    )
  end
  return image(resolved.light, light_class) .. image(resolved.dark, dark_class)
end

return M
