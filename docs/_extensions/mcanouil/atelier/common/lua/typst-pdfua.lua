--- @module "typst-pdfua"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Typst block rewrites: task lists, callout types and the document title
--- @description Pandoc writes the mark of a task as a `☐` or `☒` glyph, which
--- the fonts of the presets lack, and PDF/UA-1 stops on a glyph with no font.
--- `task_lists` writes each mark as a `kit-task` box whose alternative text
--- gives the state, in a `kit-task-list` call.
--- `mark_callout` gives each callout the type marker that `kit-callout-with`
--- reads in Typst.
--- `require_title` stops the render before Typst runs when the document has
--- no title, which the PDF needs, with a message that says what to add.

local loader = dofile((debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './') .. 'loader.lua')
local escape = loader.common('escape')

local M = {}

--- @type table<string, boolean> Ballot box marks that Pandoc writes for a task, and their state.
M.TASK_MARKS = { ['\u{2610}'] = false, ['\u{2612}'] = true }

--- @type string[] Keys of the task list settings.
local SETTING_KEYS = { 'size', 'radius' }

--- @type table<string, boolean> Typst length units that the settings accept.
local LENGTH_UNITS = { pt = true, em = true, mm = true, cm = true }

--- Answer the state of a list item that starts with a task mark.
--- @param item pandoc.Blocks Item of a bullet list
--- @return boolean|nil State: true when done, false when open, nil when the item is no task
function M.task_state(item)
  local first = item[1]
  if first == nil or (first.t ~= 'Plain' and first.t ~= 'Para') then
    return nil
  end
  local mark = first.content[1]
  if mark == nil or mark.t ~= 'Str' then
    return nil
  end
  return M.TASK_MARKS[mark.text]
end

--- Answer the Typst dictionary of the task list settings.
--- @param settings table|nil Settings: `size` and `radius`, each a Typst length such as `0.8em` or `2pt`
--- @param ctx KitContext
--- @return string Typst dictionary, `(:)` when no setting is given
local function settings_code(settings, ctx)
  local parts = {}
  for _, key in ipairs(SETTING_KEYS) do
    local value = (settings or {})[key]
    if value ~= nil then
      local text = tostring(value)
      local unit = text:match('^%d+%.?%d*(%a+)$')
      if not LENGTH_UNITS[unit] then
        ctx.stop('the task list ' .. key .. ' "' .. text .. '" is not a length; use a number with pt, em, mm or cm, for example 0.8em.')
      end
      parts[#parts + 1] = key .. ': ' .. text
    end
  end
  if #parts == 0 then
    return '(:)'
  end
  return '(' .. table.concat(parts, ', ') .. ')'
end

--- Rewrite one bullet list that has a task. Pandoc reads the mark of each
--- item on its own, so any item can be a task. A list of tasks only goes in a
--- `kit-task-list` call, which hides the bullets; in a list that also has a
--- plain item, each task gets its box and the settings, and the bullets stay.
--- @param list pandoc.BulletList
--- @param alts table<boolean, string> Alternative text of each state, as Typst strings
--- @param code string Typst dictionary of the settings
--- @return pandoc.Blocks|pandoc.BulletList|nil
local function rewrite_list(list, alts, code)
  local tasks = 0
  for _, item in ipairs(list.content) do
    if M.task_state(item) ~= nil then
      tasks = tasks + 1
    end
  end
  if tasks == 0 then
    return nil
  end
  local all = tasks == #list.content
  local extra = all and '' or (', ..' .. code)
  for _, item in ipairs(list.content) do
    local done = M.task_state(item)
    if done ~= nil then
      local inlines = item[1].content
      inlines[1] = pandoc.RawInline('typst', '#kit-task(' .. tostring(done) .. ', ' .. alts[done] .. extra .. ')')
      if inlines[2] ~= nil and inlines[2].t == 'Space' then
        inlines[2] = pandoc.RawInline('typst', ' ')
      end
    end
  end
  if not all then
    return list
  end
  return pandoc.Blocks({
    pandoc.RawBlock('typst', '#kit-task-list(settings: ' .. code .. ')['),
    list,
    pandoc.RawBlock('typst', ']'),
  })
end

--- Rewrite the task lists of a list of blocks, at any depth.
--- Each `☐` or `☒` mark at the start of a bullet item becomes a `kit-task`
--- box with the `kit-task-done` or `kit-task-open` label as alternative
--- text, and a list of tasks only goes in a `kit-task-list` call.
--- @param blocks pandoc.Blocks|pandoc.Block[]
--- @param settings table|nil Settings: `size` and `radius`, each a Typst length such as `0.8em` or `2pt`
--- @param ctx KitContext
--- @return pandoc.Blocks Blocks with the task lists rewritten
function M.task_lists(blocks, settings, ctx)
  local code = settings_code(settings, ctx)
  local alts = {
    [true] = escape.typst_string(ctx.label('kit-task-done')),
    [false] = escape.typst_string(ctx.label('kit-task-open')),
  }
  return pandoc.Blocks(blocks):walk({
    BulletList = function(list)
      return rewrite_list(list, alts, code)
    end,
  })
end

-- The Typst `callout()` call of Quarto carries no type and no appearance, so
-- each callout gets a marker as the first block of its body, which the
-- `kit-callout-with` function of `typst/elements.typ` reads.
-- Upstream: https://github.com/quarto-dev/quarto-cli/issues/15414
-- Remove when: the minimum Quarto version includes the fix.

--- Answer the Typst marker of a callout.
--- @param kind string Callout type, for example `note`
--- @param appearance string|nil Callout appearance: `default`, `simple` or `minimal`
--- @param titled boolean True when the callout has its own title
--- @return string Typst code
function M.callout_marker(kind, appearance, titled)
  return string.format(
    '#metadata((kit-callout: %s, appearance: %s, titled: %s))',
    escape.typst_string(kind),
    escape.typst_string(appearance or 'default'),
    tostring(titled)
  )
end

--- Put the type marker of a callout in front of its body.
--- @param callout table Quarto callout node, with `type`, `appearance`, `title` and `content`
--- @return table Callout
function M.mark_callout(callout)
  local titled = callout.title ~= nil and pandoc.utils.stringify(callout.title):match('%S') ~= nil
  local content = pandoc.Blocks({ pandoc.RawBlock('typst', M.callout_marker(callout.type or 'note', callout.appearance, titled)) })
  local body = callout.content
  if body ~= nil then
    if pandoc.utils.type(body) == 'Block' then
      content:insert(body)
    else
      content:extend(body)
    end
  end
  callout.content = content
  return callout
end

--- Stop the render when the document has no title.
--- A PDF/UA-1 document needs a title, and Typst stops on a document with
--- none after the whole compile; this check stops before, with a clear fix.
--- @param meta pandoc.Meta Document metadata
--- @param ctx KitContext
function M.require_title(meta, ctx)
  local title = meta.title
  if title ~= nil and pandoc.utils.stringify(title):match('%S') then
    return
  end
  ctx.stop('the document has no title, and a PDF/UA-1 document needs one; set title: in the front matter.')
end

return M
