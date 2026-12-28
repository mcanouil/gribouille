--- @module "context"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Messages, labels and errors of the extension that runs the common code
--- @description Every common function that can warn or stop takes a context as
--- its last argument. The context names the extension in each message, so no
--- common file names an extension.
--- Quarto replaces the global `error` of a filter with a logger that returns,
--- so `error` neither raises nor stops a render. `stop` raises with `assert`,
--- which unwinds to the caller, and `guard` turns the raised error into a
--- message and a non-zero exit at the filter boundary.
--- The module also reads the metadata of a document: `text` answers a value
--- as text, and `in_site` tells a page of a website or a book.

local loader = dofile((debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './') .. 'loader.lua')
local engine = loader.vendor('engine')

--- @class KitLabels
--- @field get fun(key: string): string
--- @field all fun(): table<string, string>

--- @class KitContext
--- @field name string Extension name, used in every message.
--- @field warn fun(message: string)
--- @field stop fun(message: string) Stops the render with an error.
--- @field label fun(key: string): string
--- @field guard fun(fn: function): function Turns a raised error into `stop`.

local M = {}

--- Answer a metadata value as text, or nil when it is unset or empty.
--- @param value any
--- @return string|nil
function M.text(value)
  if value == nil then
    return nil
  end
  local text = pandoc.utils.stringify(value)
  return text ~= '' and text or nil
end

--- Answer whether a page is part of a website or a book. Quarto 1 keeps the
--- `website` map out of the document metadata, and for a page from the freeze
--- cache `QUARTO_EXECUTE_INFO` is unset or names another page. The kind of the
--- project then comes from `_quarto.yml`.
--- @param meta table Document metadata
--- @return boolean
function M.in_site(meta)
  return meta.book ~= nil or engine.project_kind(meta) ~= nil
end

--- Create the context of an extension.
--- @param spec { name: string, labels: KitLabels|nil }
--- @return KitContext
function M.new(spec)
  assert(type(spec) == 'table' and type(spec.name) == 'string' and spec.name ~= '',
    'context.new: give the extension name, for example context.new({ name = "my-ext" }).')

  local prefix = '[' .. spec.name .. '] '
  local ctx = { name = spec.name }

  --- Add the extension prefix to a message, once, without the file and line
  --- that `assert` adds.
  --- @param message string
  --- @return string
  local function prefixed(message)
    message = tostring(message):gsub('^[^\n]-%.lua:%d+: ', '')
    if message:sub(1, #prefix) == prefix then
      return message
    end
    return prefix .. message
  end

  function ctx.warn(message)
    quarto.log.warning(prefixed(message))
  end

  function ctx.stop(message)
    assert(false, prefixed(message))
  end

  function ctx.label(key)
    assert(spec.labels ~= nil, prefixed('no labels were loaded; pass labels to context.new.'))
    return spec.labels.get(key)
  end

  function ctx.guard(fn)
    return function(...)
      local results = table.pack(pcall(fn, ...))
      if not results[1] then
        io.stderr:write(prefixed(results[2]), '\n')
        os.exit(1)
      end
      return table.unpack(results, 2, results.n)
    end
  end

  return ctx
end

return M
