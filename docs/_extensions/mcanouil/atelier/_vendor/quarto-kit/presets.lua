--- @module "presets"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Read the common preset files
--- @description A preset file, `<name>.yml`, holds the colour
--- tokens of the light and dark schemes, the fonts, the motif and, for a
--- preset that has one scheme only, `scheme: dark`. A file may leave a
--- derived token out; `palette.resolve` derives it.

local loader = dofile((debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './') .. 'loader.lua')

local M = {}

--- @type string[] Names of the common presets, sorted. The list is explicit,
--- because the folder also holds files that are not presets.
M.NAMES = { 'gold', 'mono', 'quarto', 'terminal' }

--- @class KitPreset
--- @field name string Preset name.
--- @field light table<string, string> Colours of the light scheme, by token.
--- @field dark table<string, string> Colours of the dark scheme, by token.
--- @field fonts { base: string, headings: string, monospace: string, generic: table<string, string> }
--- @field motif string|nil Motif name.
--- @field logo table|nil Logo of the preset, when the file names one.
--- @field scheme 'dark'|nil `dark` when the preset paints both schemes with its dark colours.

--- Convert a Pandoc metadata value to plain Lua tables and strings.
--- @param value any
--- @return any
local function plain(value)
  local kind = pandoc.utils.type(value)
  if kind == 'table' or kind == 'Meta' or kind == 'List' then
    local result = {}
    for key, item in pairs(value) do
      result[key] = plain(item)
    end
    return result
  end
  if kind == 'boolean' or kind == 'number' then
    return value
  end
  return pandoc.utils.stringify(value)
end

--- @return string[] Names of the common presets, sorted.
function M.names()
  return M.NAMES
end

--- Read a preset file.
--- Stops with the list of names for an unknown name.
--- @param name string Preset name, for example `gold`
--- @param ctx KitContext
--- @return KitPreset
function M.read(name, ctx)
  local names = M.names()
  local known = false
  for _, candidate in ipairs(names) do
    if candidate == name then
      known = true
    end
  end
  if not known then
    ctx.stop(string.format('unknown preset "%s"; use one of %s.', tostring(name), table.concat(names, ', ')))
  end
  local file = assert(io.open(loader.file(name .. '.yml'), 'r'))
  local text = file:read('a')
  file:close()
  local data = plain(pandoc.read('---\n' .. text .. '\n---\n', 'markdown').meta)
  if data.scheme ~= nil and data.scheme ~= 'dark' then
    ctx.stop(string.format('the preset "%s" sets scheme: %s; the only value is dark.', name, tostring(data.scheme)))
  end
  return {
    name = name,
    light = data.light or {},
    dark = data.dark or {},
    fonts = data.fonts or {},
    motif = data.motif,
    logo = data.logo,
    scheme = data.scheme,
  }
end

return M
