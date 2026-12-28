--- @module "labels"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Labels in the document language, with an English fallback
--- @description Reads `_language.yml` and `_language-<lang>.yml` from a list of
--- directories. A later directory wins over an earlier one, so local labels
--- can replace common ones. A key that the document language lacks falls back
--- to English, and a key that no file defines stops the render.

local loader = dofile((debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './') .. 'loader.lua')
local context = loader.common('context')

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

--- Answer the labels of the document that Quarto renders. The language is read
--- on first use, inside a filter function, where `quarto.metadata` holds it. A
--- label that the `language` metadata of the document sets wins, so a document
--- replaces a `kit-*` label as it replaces a label of Quarto.
--- @param dirs string[] Directories with `_language.yml` files, common first, local last.
--- @return KitLabels
function M.lazy(dirs)
  local loaded = nil

  local function files()
    if loaded == nil then
      loaded = M.load(dirs, context.text(quarto.metadata.get('lang')))
    end
    return loaded
  end

  local labels = {}

  function labels.get(key)
    local own = (quarto.doc.language or {})[key]
    if type(own) == 'string' then
      return own
    end
    return files().get(key)
  end

  function labels.all()
    local all = {}
    for key in pairs(files().all()) do
      all[key] = labels.get(key)
    end
    return all
  end

  return labels
end

--- @type table<string, { field: string, language: string }> Labels that follow
--- a label of Quarto: `field` of the `labels` metadata, which holds
--- `abstract-title` and `keywords-title`, then `language` of its language table.
local QUARTO_LABELS = {
  ['kit-abstract'] = { field = 'abstract', language = 'section-title-abstract' },
  ['kit-keywords'] = { field = 'keywords', language = 'title-block-keywords' },
}

--- Answer every label for Typst. The abstract and keywords labels follow the
--- labels of Quarto, so a language that Quarto translates and the common
--- labels lack keeps its own text. A `kit-*` label of the document still wins.
--- @param labels KitLabels Labels of `labels.lazy`
--- @param meta table Document metadata
--- @return table<string, string>
function M.typst(labels, meta)
  local all = labels.all()
  local language = quarto.doc.language or {}
  for key, source in pairs(QUARTO_LABELS) do
    if type(language[key]) ~= 'string' then
      local own = context.text((meta.labels or {})[source.field])
      local translated = language[source.language]
      all[key] = own or (type(translated) == 'string' and translated) or all[key]
    end
  end
  return all
end

return M
