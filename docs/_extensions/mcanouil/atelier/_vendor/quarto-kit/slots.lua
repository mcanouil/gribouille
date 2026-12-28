--- @module "slots"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Header and footer slots, and the rights line of a document
--- @description A header and a footer each have a left, a centre and a right
--- slot. A slot names a field (`title`, `author`, `rights`, `page` and so on),
--- a list of fields, or holds text. The user value of a slot wins over the
--- default of the document type, and each slot resolves to inlines that the
--- Typst page frame and the deck footer show.

local M = {}

--- @alias KitSlot { kind: 'field'|'fields'|'text'|'empty', value: string|string[]|pandoc.Inlines|nil }

--- @type string[] Slot names, in output order.
M.SLOTS = { 'left', 'centre', 'right' }

--- @type string[] Parts of the page furniture.
M.PARTS = { 'header', 'footer' }

--- @type table<string, string> Other spellings of a slot name.
local ALIASES = { center = 'centre' }

--- @type table<string, boolean> Slot names, as a set.
local SLOT_NAMES = { left = true, centre = true, right = true }

--- @type table<string, string|false> Fields that a slot can name. A string is
--- the Typst call that draws the field; `false` resolves in Lua.
M.FIELDS = {
  title = false,
  subtitle = false,
  author = false,
  date = false,
  version = false,
  chapter = '#kit-chapter-title()',
  page = '#kit-page-number()',
  speaker = false,
  event = false,
  session = false,
  rights = false,
  logo = false,
}

--- @type integer Most authors that a slot names; with more, the first name and "et al.".
M.MAX_AUTHORS = 2

--- Answer the field names, sorted, for a message.
--- @return string
local function known_fields()
  local names = {}
  for name in pairs(M.FIELDS) do
    names[#names + 1] = name
  end
  table.sort(names)
  return table.concat(names, ', ')
end

--- Answer whether a value is a list of values, not text.
--- @param value any
--- @return boolean
local function is_list(value)
  local kind = pandoc.utils.type(value)
  return kind == 'List' or (type(value) == 'table' and kind ~= 'Inlines' and value[1] ~= nil)
end

--- Read one slot value.
--- @param value any Field name, list of field names, text or inlines, or false for an empty slot
--- @param where string Place of the value, for the message
--- @param ctx KitContext
--- @return KitSlot
local function read_slot(value, where, ctx)
  if value == false then
    return { kind = 'empty' }
  end
  if is_list(value) then
    local names = {}
    for _, item in ipairs(value) do
      local name = type(item) == 'string' and item or pandoc.utils.stringify(item)
      if M.FIELDS[name] == nil then
        ctx.stop(string.format('unknown field "%s" in the slot list %s; use %s.', name, where, known_fields()))
      end
      names[#names + 1] = name
    end
    return { kind = 'fields', value = names }
  end
  local text = type(value) == 'string' and value or pandoc.utils.stringify(value)
  if text == '' then
    return { kind = 'empty' }
  end
  if M.FIELDS[text] ~= nil then
    return { kind = 'field', value = text }
  end
  return { kind = 'text', value = pandoc.utils.type(value) == 'Inlines' and value or pandoc.Inlines(text) }
end

--- Read the slots that the user sets in one part, with the `center` alias.
--- @param part string `header` or `footer`
--- @param options table|nil User slots of the part
--- @param ctx KitContext
--- @return table<string, any>
local function user_slots(part, options, ctx)
  local slots = {}
  for key, value in pairs(options or {}) do
    local slot = ALIASES[key] or key
    if not SLOT_NAMES[slot] then
      ctx.stop(string.format('unknown slot "%s.%s"; use left, centre (or center) and right.', part, key))
    end
    if slots[slot] ~= nil then
      ctx.stop(string.format('both "%s.centre" and "%s.center" are set; keep one.', part, part))
    end
    slots[slot] = value
  end
  return slots
end

--- Answer the header and footer slots: the user value of each slot, or the default.
--- @param user { header: table|nil, footer: table|nil }|nil Slots that the user sets, from the extension options
--- @param defaults { header: table, footer: table } Default slots of the document type
--- @param ctx KitContext
--- @return { header: { left: KitSlot, centre: KitSlot, right: KitSlot }, footer: { left: KitSlot, centre: KitSlot, right: KitSlot } }
function M.furniture(user, defaults, ctx)
  user = user or {}
  local furniture = {}
  for _, part in ipairs(M.PARTS) do
    local chosen = user_slots(part, user[part], ctx)
    furniture[part] = {}
    for _, slot in ipairs(M.SLOTS) do
      local value = chosen[slot]
      if value == nil then
        value = (defaults[part] or {})[slot] or ''
      end
      furniture[part][slot] = read_slot(value, part .. '.' .. slot, ctx)
    end
  end
  return furniture
end

--- Answer whether a slot names a field, alone or in a list.
--- @param slot KitSlot
--- @param name string Field name
--- @return boolean
function M.slot_names(slot, name)
  if slot.kind == 'fields' then
    return pandoc.List(slot.value):includes(name)
  end
  return slot.kind == 'field' and slot.value == name
end

--- Answer whether a part names a field in one of its slots, alone or in a list.
--- @param part table<string, KitSlot>
--- @param name string Field name
--- @return boolean
function M.names_field(part, name)
  for _, slot in ipairs(M.SLOTS) do
    if M.slot_names(part[slot], name) then
      return true
    end
  end
  return false
end

--- Answer whether the page number goes on its own line below the footer:
--- when no slot names `page` and the footer is not empty.
--- @param furniture table Result of `slots.furniture`
--- @return boolean
function M.page_line(furniture)
  local footer = furniture.footer
  if footer.left.kind == 'empty' and footer.centre.kind == 'empty' and footer.right.kind == 'empty' then
    return false
  end
  return not (M.names_field(furniture.header, 'page') or M.names_field(footer, 'page'))
end

--- Answer a metadata value as inlines, or nil when it is unset or empty.
--- A list joins its items with a comma.
--- @param value any
--- @return pandoc.Inlines|nil
local function inlines_of(value)
  if value == nil then
    return nil
  end
  local kind = pandoc.utils.type(value)
  local inlines
  if kind == 'Blocks' then
    inlines = pandoc.utils.blocks_to_inlines(value)
  elseif kind == 'List' then
    inlines = pandoc.Inlines({})
    for _, item in ipairs(value) do
      local part = inlines_of(item)
      if part ~= nil then
        if #inlines > 0 then
          inlines:extend({ pandoc.Str(','), pandoc.Space() })
        end
        inlines:extend(part)
      end
    end
  elseif kind == 'table' then
    return nil
  else
    inlines = pandoc.Inlines(value)
  end
  return #inlines > 0 and inlines or nil
end

--- Answer whether a metadata value is a map.
--- @param value any
--- @return boolean
local function is_map(value)
  return pandoc.utils.type(value) == 'table' and value[1] == nil
end

--- Answer the copyright and the licence of a document: the copyright from
--- `copyright.statement`, or "© year holder", or a plain `copyright`; the
--- licence from `license.text`, or `license.type`, or a plain `license`.
--- @param meta table Document metadata
--- @return pandoc.Inlines|nil copyright
--- @return pandoc.Inlines|nil licence
function M.copyright_licence(meta)
  local copyright, licence
  local value = meta.copyright
  if is_map(value) then
    copyright = inlines_of(value.statement)
    if copyright == nil and value.holder ~= nil then
      copyright = pandoc.Inlines({ pandoc.Str('©'), pandoc.Space() })
      if value.year ~= nil then
        copyright:extend(pandoc.Inlines(value.year))
        copyright:insert(pandoc.Space())
      end
      copyright:extend(pandoc.Inlines(value.holder))
    end
  else
    copyright = inlines_of(value)
  end
  value = meta.license
  if is_map(value) then
    licence = inlines_of(value.text) or inlines_of(value.type)
  else
    licence = inlines_of(value)
  end
  return copyright, licence
end

--- Answer the rights line of a document: the version, the copyright and the
--- licence that are set, joined by a middle dot.
--- @param meta table Document metadata
--- @return pandoc.Inlines Rights, empty when none is set
function M.rights(meta)
  local copyright, licence = M.copyright_licence(meta)
  local rights = pandoc.Inlines({})
  for _, part in ipairs({ inlines_of(meta.version) or false, copyright or false, licence or false }) do
    if part then
      if #rights > 0 then
        rights:extend({ pandoc.Space(), pandoc.Str('·'), pandoc.Space() })
      end
      rights:extend(part)
    end
  end
  return rights
end

--- Answer the author names, joined by commas, or the first name and "et al."
--- when there are more than `slots.MAX_AUTHORS`.
--- @param meta table Document metadata
--- @param et_al string Label after the first name
--- @return pandoc.Inlines
local function author_names(meta, et_al)
  local entries = meta['by-author'] or meta.author
  if entries == nil then
    return pandoc.Inlines({})
  end
  if pandoc.utils.type(entries) ~= 'List' and not (type(entries) == 'table' and entries[1] ~= nil) then
    entries = { entries }
  end
  local names = {}
  for _, entry in ipairs(entries) do
    local name = entry
    if pandoc.utils.type(entry) == 'table' and entry.name ~= nil then
      name = entry.name
      if pandoc.utils.type(name) == 'table' then
        name = name.literal or pandoc.Inlines(
          ((pandoc.utils.stringify(name.given or '') .. ' ' .. pandoc.utils.stringify(name.family or '')):gsub('^%s+', ''):gsub('%s+$', '')))
      end
    end
    local inlines = inlines_of(name)
    if inlines ~= nil then
      names[#names + 1] = inlines
    end
  end
  local result = pandoc.Inlines({})
  if #names > M.MAX_AUTHORS then
    result:extend(names[1])
    result:extend({ pandoc.Space(), pandoc.Str(et_al) })
    return result
  end
  for index, name in ipairs(names) do
    if index > 1 then
      result:extend({ pandoc.Str(','), pandoc.Space() })
    end
    result:extend(name)
  end
  return result
end

--- Answer the content of a slot, with each field of a list resolved on its own
--- and joined by a space. A field with no content leaves no space.
--- @param slot KitSlot
--- @param resolve fun(slot: KitSlot): pandoc.Inlines Content of a slot that is no list
--- @return pandoc.Inlines
function M.content(slot, resolve)
  if slot.kind ~= 'fields' then
    return resolve(slot)
  end
  local joined = pandoc.Inlines({})
  for _, name in ipairs(slot.value) do
    local part = resolve({ kind = 'field', value = name })
    if #part > 0 then
      if #joined > 0 then
        joined:insert(pandoc.Space())
      end
      joined:extend(part)
    end
  end
  return joined
end

--- Answer the content of a slot. A field with no value gives empty inlines.
--- `title`, `subtitle`, `date` and `version` read the metadata key of the
--- same name; `author` the authors; `event`, `session` and `logo` the
--- settings; `speaker` the authors and the event, joined by a middle dot;
--- `rights` see `slots.rights`; `chapter` and `page` are Typst calls, empty
--- in other formats.
--- @param slot KitSlot Slot from `slots.furniture`
--- @param meta table Document metadata
--- @param settings { format: 'typst'|'html'|'revealjs', et_al: string, event: any, session: string|nil, logo: string|nil }|nil `session` is the session text, for example "Session 2"; `logo` is the Typst function of `logo.typst`.
--- @return pandoc.Inlines
function M.resolve(slot, meta, settings)
  settings = settings or {}
  local et_al = settings.et_al or 'et al.'
  if slot.kind == 'empty' then
    return pandoc.Inlines({})
  end
  if slot.kind == 'text' then
    return slot.value
  end
  if slot.kind == 'fields' then
    return M.content(slot, function(field) return M.resolve(field, meta, settings) end)
  end
  local name = slot.value
  local call = M.FIELDS[name]
  if call then
    return settings.format == 'typst' and pandoc.Inlines({ pandoc.RawInline('typst', call) }) or pandoc.Inlines({})
  end
  if name == 'logo' then
    if settings.format ~= 'typst' or settings.logo == nil then
      return pandoc.Inlines({})
    end
    -- Weak spacing collapses at the edge of the slot and keeps the logo clear of a field beside it.
    local gap = '#h(0.75em, weak: true)'
    return pandoc.Inlines({ pandoc.RawInline('typst', gap .. '#box((' .. settings.logo .. ')(height: 12pt))' .. gap) })
  end
  if name == 'author' then
    return author_names(meta, et_al)
  end
  if name == 'event' then
    return inlines_of(settings.event) or pandoc.Inlines({})
  end
  if name == 'speaker' then
    local inlines = author_names(meta, et_al)
    local event = inlines_of(settings.event)
    if event ~= nil then
      if #inlines > 0 then
        inlines:extend({ pandoc.Space(), pandoc.Str('·'), pandoc.Space() })
      end
      inlines:extend(event)
    end
    return inlines
  end
  if name == 'session' then
    return inlines_of(settings.session) or pandoc.Inlines({})
  end
  if name == 'rights' then
    return M.rights(meta)
  end
  return inlines_of(meta[name]) or pandoc.Inlines({})
end

return M
