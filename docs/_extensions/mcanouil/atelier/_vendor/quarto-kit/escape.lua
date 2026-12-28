--- @module "escape"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Lua values as Typst source
--- @description One place that turns Lua text and values into Typst literals,
--- for the metadata and raw blocks that glue and common code write.

local M = {}

--- Format text as a quoted Typst string.
--- @param text string Text
--- @return string Typst string literal, with quotes, backslashes and line breaks escaped
function M.typst_string(text)
  local escaped = tostring(text)
    :gsub('\\', '\\\\')
    :gsub('"', '\\"')
    :gsub('\r', '\\r')
    :gsub('\n', '\\n')
    :gsub('\t', '\\t')
  return '"' .. escaped .. '"'
end

--- Answer whether a table is a sequence: keys 1 to n with no gap.
--- @param value table
--- @return boolean
local function is_array(value)
  local count = 0
  for _ in pairs(value) do
    count = count + 1
  end
  for index = 1, count do
    if value[index] == nil then
      return false
    end
  end
  return true
end

--- Format a Lua value as a Typst literal.
--- A string becomes a Typst string, a number a number, a boolean `true` or
--- `false`, nil `none`, a sequence an array, and any other table a dictionary
--- with its keys sorted.
--- @param value any Lua value
--- @return string Typst literal
function M.typst_literal(value)
  local kind = type(value)
  if value == nil then
    return 'none'
  elseif kind == 'string' then
    return M.typst_string(value)
  elseif kind == 'number' then
    assert(value == value and value ~= math.huge and value ~= -math.huge,
      'escape.typst_literal: Typst has no literal for ' .. tostring(value) .. '.')
    if math.type(value) == 'integer' or value == math.floor(value) then
      return string.format('%d', value)
    end
    return string.format('%.6g', value)
  elseif kind == 'boolean' then
    return value and 'true' or 'false'
  elseif kind == 'table' then
    if next(value) == nil then
      return '()'
    end
    if is_array(value) then
      local items = {}
      for _, item in ipairs(value) do
        items[#items + 1] = M.typst_literal(item)
      end
      local trailing = #items == 1 and ',' or ''
      return '(' .. table.concat(items, ', ') .. trailing .. ')'
    end
    local keys = {}
    for key in pairs(value) do
      keys[#keys + 1] = tostring(key)
    end
    table.sort(keys)
    local pairs_out = {}
    for _, key in ipairs(keys) do
      local item = value[key]
      if item == nil then
        item = value[tonumber(key)]
      end
      pairs_out[#pairs_out + 1] = M.typst_string(key) .. ': ' .. M.typst_literal(item)
    end
    return '(' .. table.concat(pairs_out, ', ') .. ')'
  end
  assert(false, 'escape.typst_literal: cannot write a ' .. kind .. ' value as Typst.')
end

return M
