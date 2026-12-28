--- @module "logo"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Logo of a document, for every format
--- @description Resolves the logo of a document: the front matter `logo`,
--- else the logo of the brand, else a fallback logo that the extension gives,
--- with a light and a dark image and one alt text. `logo: false` turns the
--- logo off. A user logo with no alt text warns, and every format then draws
--- it as decoration: an empty `alt` in HTML and an artefact in Typst.

local loader = dofile((debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './') .. 'loader.lua')
local str = loader.vendor('string')
local metadata = loader.vendor('metadata')
local data_uri = loader.common('data-uri')
local escape = loader.common('escape')
local text = loader.common('context').text

local M = {}

--- @class KitLogo
--- @field light string|nil Light image file.
--- @field dark string|nil Dark image file.
--- @field alt string|nil Alt text, nil when the logo is decorative.
--- @field width string|nil Width that the extension sets, for example `3cm`.

--- @type string[] Sizes of a brand logo, in order of preference.
M.SIZES = { 'medium', 'small', 'large' }

--- @type table<string, boolean> Sizes of a brand logo, as a set.
local IS_SIZE = { small = true, medium = true, large = true }

--- Answer whether a file exists.
--- @param path string
--- @return boolean
local function exists(path)
  local file = io.open(path, 'rb')
  if file ~= nil then
    file:close()
  end
  return file ~= nil
end

--- Answer whether the path of a logo is a URL.
--- @param path string
--- @return boolean
local function is_url(path)
  return path:match('^%a[%w+.-]*://') ~= nil
end

--- Answer the place of a logo file. A path is relative to the document, or
--- to the project when the file is not next to the document or the path
--- starts with `/`. A URL stays as it is.
--- @param path string Path as the front matter or the brand gives it
--- @return string Path to open
function M.locate(path)
  if is_url(path) then
    return path
  end
  local project = quarto.project and quarto.project.directory
  if path:sub(1, 1) == '/' then
    if project ~= nil and exists(pandoc.path.join({ project, path:sub(2) })) then
      return pandoc.path.join({ project, path:sub(2) })
    end
    return path
  end
  local beside = data_uri.from_document(path)
  if exists(beside) or project == nil then
    return beside
  end
  local from_project = pandoc.path.join({ project, path })
  return exists(from_project) and from_project or beside
end

--- Answer the path and the alt text of one image: a path, or a map with `path` and `alt`.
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

--- Answer a logo in Quarto's `logo` shape: a path, a map with `path` and
--- `alt`, or a map with `light`, `dark` and `alt`. A source with one image
--- gives it to both schemes. The alt text is the one of the map, else the
--- outer alt (such as a navbar `logo-alt`), else the alt of either image.
--- Upstream: https://github.com/quarto-dev/quarto-cli/issues/15165
--- Quarto ignores `logo-alt` when `logo` has the light and dark form, so the
--- caller passes `logo-alt` as the outer alt.
--- Remove when: the minimum Quarto applies `logo-alt` to light and dark logos.
--- @param value any Logo value
--- @param alt string|nil Outer alt text, such as `logo-alt`
--- @return KitLogo|nil Paths as the source gives them
function M.from_source(value, alt)
  if value == nil or value == false then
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
  if light == nil then
    return nil
  end
  return { light = light, dark = dark or light, alt = alt or light_alt or dark_alt }
end

--- Answer the logo of the brand, from the first size it has.
--- @param sizes string[]|nil Sizes or logo names to try, in order
--- @return KitLogo|nil
local function from_brand(sizes)
  if quarto.brand == nil or quarto.brand.get_logo == nil then
    return nil
  end
  for _, size in ipairs(sizes or M.SIZES) do
    local light = quarto.brand.get_logo('light', size)
    local dark = quarto.brand.get_logo('dark', size)
    if light ~= nil or dark ~= nil then
      return M.from_source({
        light = light and { path = light.path, alt = light.alt },
        dark = dark and { path = dark.path, alt = dark.alt },
      }, nil)
    end
  end
  return nil
end

--- Answer the `logo` of the front matter as the YAML gives it. The filter
--- metadata has been through smart typography, which turns `--` into a dash
--- in a path, and Quarto fills it from the brand, so the project metadata of
--- the render, which keeps the YAML as written, comes first.
--- @param meta table Document metadata
--- @return any
local function written_logo(meta)
  local project = metadata.get_project_metadata()
  if project ~= nil and project.logo ~= nil then
    return project.logo
  end
  return meta.logo
end

--- Resolve the logo of a document.
--- @param meta table Document metadata
--- @param settings { fallback: KitLogo|nil, dark_only: boolean|nil, width: string|nil }|nil `fallback` is the logo of the extension (absolute paths, never warns); `dark_only` gives the dark image to both schemes.
--- @param ctx KitContext
--- @return KitLogo|nil Nil for `logo: false` or no logo; warns when a user logo has no alt text.
function M.resolve(meta, settings, ctx)
  settings = settings or {}
  local value = written_logo(meta)
  if value == false or text(value) == 'false' then
    return nil
  end
  local found
  local name = value ~= nil and pandoc.utils.type(value) ~= 'table' and text(value) or nil
  if name ~= nil then
    found = from_brand({ name })
    if found == nil and IS_SIZE[name] then
      ctx.warn(string.format(
        'the logo "%s" names a size of the brand logo, but the brand has no logo of that size. '
          .. 'Add the logo to _brand.yml, or give a path.', name))
      return nil
    end
  end
  found = found or M.from_source(value, nil) or from_brand(nil)
  local resolved
  if found ~= nil then
    resolved = { light = M.locate(found.light), dark = M.locate(found.dark), alt = found.alt }
    if resolved.alt == nil then
      ctx.warn(string.format(
        'the logo "%s" has no alt text, so it is decorative. Add alt to the logo in _brand.yml or in the front matter.',
        resolved.light:match('([^/\\]+)$') or resolved.light))
    end
  elseif settings.fallback ~= nil then
    local fallback = settings.fallback
    resolved = { light = fallback.light or fallback.dark, dark = fallback.dark or fallback.light, alt = fallback.alt }
  else
    return nil
  end
  if settings.dark_only then
    resolved.light = resolved.dark
  end
  resolved.width = settings.width
  return resolved
end

--- Answer the `src` of a logo image: a data URI for a local file, so no
--- path breaks in a page of a subfolder, or the URL as it is.
--- @param path string
--- @return string
local function source_of(path)
  if is_url(path) then
    return path
  end
  return data_uri.encode(path, 'logo')
end

--- Answer the images of a logo as HTML: one image with no scheme class
--- when both schemes show the same file, so that no scheme hides it, else
--- a light and a dark image, each with the class of its scheme.
--- @param resolved KitLogo Logo from `logo.resolve`
--- @param classes string|{ light: string, dark: string } One class for a single image, or the class of each scheme
--- @return string HTML
function M.images_html(resolved, classes)
  local function img(path, class)
    local class_attribute = class and (' class="' .. str.escape_attribute(class) .. '"') or ''
    local width = resolved.width and (' style="width:' .. str.escape_attribute(resolved.width) .. '"') or ''
    return string.format('<img%s src="%s" alt="%s"%s>',
      class_attribute, str.escape_attribute(source_of(path)), str.escape_attribute(resolved.alt or ''), width)
  end
  if type(classes) == 'string' then
    return img(resolved.light, classes)
  end
  if resolved.light == resolved.dark then
    return img(resolved.light, nil)
  end
  return img(resolved.light, classes.light) .. img(resolved.dark, classes.dark)
end

--- Answer the logo as a Typst function that takes the arguments of
--- `image()`, for example `height`, with the bytes of the file embedded.
--- A logo with no alt text is an artefact, as PDF/UA-1 needs. Typst cannot
--- fetch a file, so a logo given as a URL warns and is left out.
--- @param resolved KitLogo Logo from `logo.resolve`
--- @param scheme 'light'|'dark'|nil Scheme of the PDF, default `light`
--- @param ctx KitContext
--- @return string|nil Typst code, or nil for a URL
function M.typst(resolved, scheme, ctx)
  local path = resolved[scheme or 'light'] or resolved.light
  if is_url(path) then
    ctx.warn(string.format('the logo "%s" is a URL, which Typst cannot read, so the PDF has no logo; use a local file.', path))
    return nil
  end
  local content = data_uri.read(path, 'logo')
  local parts = {}
  for index = 1, #content, 4096 do
    parts[#parts + 1] = table.concat({ content:byte(index, math.min(index + 4095, #content)) }, ',')
  end
  local picture = string.format('image(bytes((%s,)), format: %s, alt: %s, ..args)',
    table.concat(parts, ','), escape.typst_string(data_uri.kind(path, 'logo').typst), escape.typst_literal(resolved.alt))
  if resolved.alt == nil then
    picture = 'pdf.artifact(' .. picture .. ')'
  end
  return '(..args) => ' .. picture
end

return M
