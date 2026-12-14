--- @module "labels"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Labels in the document language, with an English fallback
--- @description Reads `_language.yml` and `_language-<lang>.yml` from a list of
--- directories. A later directory wins over an earlier one, so local labels
--- can replace common ones. A key that the document language lacks falls back
--- to English, and a key that no file defines stops the render.

local M = {}

--- Read one language file.
--- @param path string File path
--- @return table<string, string>|nil Label of each key, or nil when the file does not exist
function M.read(path)
  local file = io.open(path, 'r')
  if file == nil then
    return nil
  end
  local text = file:read('a')
  file:close()
  local meta = pandoc.read('---\n' .. text .. '\n---\n', 'markdown-smart').meta
  local labels = {}
  for key, value in pairs(meta) do
    labels[key] = pandoc.utils.stringify(value)
  end
  return labels
end

--- Answer the language file names to read, from the most general to the most specific.
--- @param lang string|nil Document language, for example `fr` or `en-GB`
--- @return string[] File names, English first
local function file_names(lang)
  local names = { '_language.yml' }
  if lang == nil or lang == '' then
    return names
  end
  local base = lang:match('^(%a+)')
  if base ~= nil and base:lower() ~= 'en' then
    names[#names + 1] = '_language-' .. base:lower() .. '.yml'
  end
  if lang:find('-', 1, true) then
    names[#names + 1] = '_language-' .. lang .. '.yml'
  end
  return names
end

--- Merge the labels of one file into a table.
--- @param into table<string, string>
--- @param from table<string, string>|nil
local function merge(into, from)
  for key, value in pairs(from or {}) do
    into[key] = value
  end
end

--- Load the labels of a document.
--- @param dirs string[] Directories with `_language.yml` files, common first, local last.
--- @param lang string|nil Document language, for example `fr` or `en-GB`.
--- @return KitLabels A table with `get(key)` and `all()`; a later directory wins.
function M.load(dirs, lang)
  assert(type(dirs) == 'table' and #dirs > 0, 'labels.load: give at least one directory with a _language.yml file.')

  local english, translated = {}, {}
  for _, dir in ipairs(dirs) do
    local separator = dir:match('[/\\]$') and '' or '/'
    for index, name in ipairs(file_names(lang)) do
      local read = M.read(dir .. separator .. name)
      if index == 1 then
        merge(english, read)
      else
        merge(translated, read)
      end
    end
  end

  local labels = {}

  function labels.get(key)
    local value = translated[key]
    if value == nil then
      value = english[key]
    end
    assert(value ~= nil, string.format(
      'unknown label "%s"; add it to _language.yml and the other language files.', tostring(key)))
    return value
  end

  function labels.all()
    local all = {}
    for key in pairs(english) do
      all[key] = labels.get(key)
    end
    for key in pairs(translated) do
      all[key] = labels.get(key)
    end
    return all
  end

  return labels
end

return M
