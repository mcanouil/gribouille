--- @module "fonts"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Font families for CSS and Typst, and the HTML font preloads
--- @description A family is one family name or a CSS font stack.
--- `preload` reads the `@font-face` rules of `fonts.css` in the fonts folder
--- of the extension, so the font files and their names stay in each extension.

local M = {}

--- @type table<string, boolean> CSS generic families, which Typst does not know.
local GENERIC_FAMILIES = {
  serif = true, ['sans-serif'] = true, monospace = true, cursive = true, fantasy = true,
  ['system-ui'] = true, ['ui-serif'] = true, ['ui-sans-serif'] = true, ['ui-monospace'] = true,
  ['ui-rounded'] = true, math = true, emoji = true, fangsong = true,
}

--- @type table<string, string> Font that Typst embeds, used after the family of each role for the
--- characters that the family lacks, so that every glyph has a font in a PDF/UA document.
M.FALLBACK = {
  base = 'Libertinus Serif',
  headings = 'Libertinus Serif',
  monospace = 'DejaVu Sans Mono',
}

--- Format a font family as a CSS value. A single family is quoted and
--- followed by the generic family; a CSS stack is kept as it is.
--- @param family string Font family or CSS font stack
--- @param generic string CSS generic family, for example `serif`
--- @return string CSS value
function M.css_family(family, generic)
  if family:find(',', 1, true) then
    return family
  end
  return '"' .. family .. '", ' .. generic
end

--- Split a CSS font stack into family names, without quotes and without CSS generic families.
--- @param family string|nil
--- @return string[]
local function names(family)
  local result = {}
  for part in tostring(family or ''):gmatch('[^,]+') do
    local name = part:gsub('^%s+', ''):gsub('%s+$', ''):gsub('^["\']', ''):gsub('["\']$', '')
    if name ~= '' and not GENERIC_FAMILIES[name:lower()] then
      result[#result + 1] = name
    end
  end
  return result
end

--- Answer the Typst family list of a font: its family names, or those of
--- `fallback` when it names only CSS generic families, then the font that
--- Typst embeds for the role.
--- @param family string Font family or CSS font stack
--- @param fallback string|nil Family of the preset for the same role
--- @param role 'base'|'headings'|'monospace'|nil Font role, `base` when nil
--- @return string[] Family names
function M.typst_list(family, fallback, role)
  local list = names(family)
  if #list == 0 then
    list = names(fallback)
  end
  local embedded = M.FALLBACK[role or 'base'] or M.FALLBACK.base
  for _, name in ipairs(list) do
    if name == embedded then
      return list
    end
  end
  list[#list + 1] = embedded
  return list
end

--- Answer whether a weight value of an `@font-face` rule covers a weight.
--- @param value string|nil `400`, `bold` or a range such as `100 800`
--- @param weight integer
--- @return boolean
local function covers(value, weight)
  local text = (value or '400'):lower()
  text = text:gsub('normal', '400'):gsub('bold', '700')
  local low, high = text:match('^%s*(%d+)%s+(%d+)%s*$')
  if low ~= nil then
    return tonumber(low) <= weight and weight <= tonumber(high)
  end
  return tonumber(text:match('%d+')) == weight
end

--- Read the upright faces of `fonts.css`.
--- @param fonts_dir string
--- @return { family: string, weight: string|nil, file: string }[]|nil Faces, or nil when there is no `fonts.css`
local function faces(fonts_dir)
  local file = io.open(fonts_dir .. 'fonts.css', 'r')
  if file == nil then
    return nil
  end
  local css = file:read('a'):gsub('/%*.-%*/', '')
  file:close()
  local result = {}
  for body in css:gmatch('@font%-face%s*(%b{})') do
    local family = body:match('font%-family:%s*["\']?([^;"\']+)')
    local style = body:match('font%-style:%s*([%a]+)') or 'normal'
    local weight = body:match('font%-weight:%s*([^;]+)')
    local url = body:match('url%(%s*["\']?([^"\')]+%.woff2)')
    if family ~= nil and url ~= nil and style == 'normal' then
      result[#result + 1] = { family = family, weight = weight, file = url:gsub('^%./', '') }
    end
  end
  return result
end

--- Answer the preload entries of the regular and bold faces of each family
--- of each scheme, and of the monospace family when the page has code. With
--- `options.monospace_regular`, a page with no code also preloads the regular
--- monospace face. Each entry is a `stylesheets` item of
--- `quarto.doc.add_html_dependency`, whose `attribs` turn the link into a font
--- preload.
--- @param fonts_dir string Fonts folder of the extension, with a trailing separator, that holds `fonts.css`
--- @param families table<string, { base: string|nil, monospace: string|nil }> Families by scheme; leave out a family that the brand sets
--- @param has_code boolean Whether the page has a code block
--- @param ctx KitContext
--- @param options { monospace_regular: boolean|nil }|nil
--- @return { name: string, path: string, attribs: table<string, string> }[]
function M.preload(fonts_dir, families, has_code, ctx, options)
  local known = faces(fonts_dir)
  if known == nil then
    ctx.warn('no fonts.css in ' .. fonts_dir .. '; the fonts are not preloaded.')
    return {}
  end
  local entries, seen, warned = {}, {}, {}
  local function add(family, weights)
    local found = false
    for _, weight in ipairs(weights) do
      for _, face in ipairs(known) do
        if face.family == family and covers(face.weight, weight) then
          found = true
          if not seen[face.file] then
            seen[face.file] = true
            entries[#entries + 1] = {
              name = face.file,
              path = fonts_dir .. face.file,
              attribs = { rel = 'preload', as = 'font', type = 'font/woff2', crossorigin = '' },
            }
          end
          break
        end
      end
    end
    if not found and not warned[family] then
      warned[family] = true
      ctx.warn(string.format('fonts.css has no upright face of "%s"; it is not preloaded.', family))
    end
  end
  for _, scheme in ipairs({ 'light', 'dark' }) do
    local set = families[scheme] or {}
    for _, family in ipairs(names(set.base)) do
      add(family, { 400, 700 })
      break
    end
    local monospace_weights = nil
    if has_code then
      monospace_weights = { 400, 700 }
    elseif options ~= nil and options.monospace_regular then
      monospace_weights = { 400 }
    end
    if monospace_weights ~= nil then
      for _, family in ipairs(names(set.monospace)) do
        add(family, monospace_weights)
        break
      end
    end
  end
  return entries
end

return M
