--- Atelier - Furniture
--- @module "furniture"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Header and footer slots of Atelier pages and decks.
--- @description Reads the `header`, `footer`, `event` and `session` options
--- of `extensions.atelier`, gives them to `common/lua/slots.lua` with the
--- defaults of the format, and resolves each slot. Atelier shows the rights
--- as the copyright and the licence, with no `version`, and draws the logo of
--- a Typst page at 9pt.

local atelier = require(quarto.utils.resolve_path('kit.lua'):gsub('%.lua$', ''))
local slots = atelier.loader.common('slots')
local workshop = atelier.loader.common('workshop')
local core = require(quarto.utils.resolve_path('workshop/core.lua'):gsub('%.lua$', ''))

local M = {}

local options = core.read_options

--- Answer the session of a workshop, from `extensions.atelier.session`.
--- @param meta table
--- @return { number: string|nil, text: string|nil }
local function session(meta)
  local value = options(meta).session
  local plain = {}
  if type(value) == 'table' then
    for _, key in ipairs({ 'number', 'total' }) do
      plain[key] = value[key] ~= nil and pandoc.utils.stringify(value[key]) or nil
    end
  end
  return workshop.session({ session = plain }, atelier.ctx)
end

--- Answer the header and the footer slots: the user value of each slot, or
--- the default.
--- @param meta table
--- @param defaults { header: table, footer: table }
--- @return table `header` and `footer`, each with `left`, `centre` and `right` slots
function M.read(meta, defaults)
  local opts = options(meta)
  return slots.furniture({ header = opts.header, footer = opts.footer }, defaults, atelier.ctx)
end

--- Answer the copyright and the licence on one line, copyright first:
--- "© 2026 Ana Diaz · CC BY 4.0", or nil when neither is set.
--- @param meta table
--- @return pandoc.Inlines|nil
function M.rights(meta)
  local copyright, licence = slots.copyright_licence(meta)
  if copyright == nil or licence == nil then
    return copyright or licence
  end
  local inlines = pandoc.Inlines(copyright)
  inlines:extend({ pandoc.Space(), pandoc.Str('·'), pandoc.Space() })
  inlines:extend(licence)
  return inlines
end

--- Answer the kicker of a title slide: the session of a workshop, as
--- "Session 2 of 7", else the event, or nil.
--- @param meta table
--- @return pandoc.Inlines|nil
function M.kicker(meta)
  local text = session(meta).text
  if text ~= nil then
    return pandoc.Inlines(text)
  end
  local event = options(meta).event
  return event ~= nil and pandoc.Inlines(pandoc.utils.stringify(event)) or nil
end

--- Answer a field resolver for one document. `rights` gives `M.rights`, and
--- in Typst `logo` gives the logo of the page at 9pt; the other fields come
--- from `slots.resolve`, with the event and the session ("Session 2").
--- @param meta table Metadata that the fields read
--- @param format 'typst'|'revealjs'
--- @param logo string|nil Typst expression of the logo, for `logo` in Typst
--- @return fun(slot: KitSlot): pandoc.Inlines
function M.resolver(meta, format, logo)
  local number = session(meta).number
  local settings = {
    format = format,
    et_al = atelier.ctx.label('kit-et-al'),
    event = options(meta).event,
    session = number and (atelier.ctx.label('kit-ws-session') .. ' ' .. number) or nil,
  }
  return function(slot)
    if slot.kind == 'field' and slot.value == 'rights' then
      return M.rights(meta) or pandoc.Inlines({})
    end
    if slot.kind == 'field' and slot.value == 'logo' and format == 'typst' then
      if logo == nil then
        return pandoc.Inlines({})
      end
      return pandoc.Inlines({ pandoc.RawInline('typst', '#box((' .. logo .. ')(height: 9pt))') })
    end
    return slots.resolve(slot, meta, settings)
  end
end

--- Answer the content of a slot, with each field of a list resolved on its
--- own and joined by a space.
--- @param slot KitSlot
--- @param resolve fun(slot: KitSlot): pandoc.Inlines Resolver from `M.resolver`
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

return M
