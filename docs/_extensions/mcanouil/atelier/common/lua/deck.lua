--- @module "deck"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Slide types of a Reveal.js deck
--- @description Marks the dark slides and the section slides, merges the
--- `state` of the author into `data-state`, numbers the section slides,
--- shrinks long titles, fills the three footer slots with no script that
--- measures them, and writes the `kit-title-slide` metadata that
--- `common/revealjs/title-slide.html` reads.
--- The colours, the ground gradient and the motif come from
--- `common/scss/deck.scss`, which keys on the classes set here.
--- Every option reaches this module in a `settings` table from the glue.

local M = {}

--- @type string Class of a slide that the author sets to the dark scheme.
M.DARK_CLASS = 'dark'

--- @type string Class that tells Reveal.js and Quarto that a slide has a dark background, so the footer and the slide number follow.
M.DARK_BACKGROUND_CLASS = 'has-dark-background'

--- @type string State of the slides with no footer, no slide number, no menu button and no progress bar.
M.BARE_STATE = 'kit-bare'

--- @type string State of the slides with a dark background, so the footer, the slide number and the buttons follow.
M.DARK_STATE = 'kit-dark'

--- @type string Class of the title slide.
M.TITLE_CLASS = 'kit-title-slide'

--- @type string Class of a section slide.
M.SECTION_CLASS = 'kit-section'

--- @type string Class of a slide with the corner motif on its background.
M.MOTIF_CLASS = 'kit-motif'

--- @type string Class of a title or section slide with a long title.
M.LONG_CLASS = 'kit-long'

--- @type table<string, string> Class of each background of the title and section slides.
M.BACKGROUND_CLASSES = { flat = 'kit-flat', ground = 'kit-ground' }

--- @type table<string, integer> Length, in characters, above which a title is long.
M.LONG_LIMITS = { title = 48, section = 32 }

--- @type table<string, string> Format of each section number style.
M.NUMBER_STYLES = { decimal = '%d', padded = '%02d' }

--- @type string[] Footer slots, in order.
M.SLOTS = { 'left', 'centre', 'right' }

--- @type string[] Slide attributes that paint a background, without the `data-` prefix.
local BACKGROUND_PAINTS = {
  'background', 'background-color', 'background-image', 'background-gradient', 'background-video', 'background-iframe',
}

--- Answer the sorted keys of a table, for messages.
--- @param map table
--- @return string
local function names(map)
  local list = {}
  for key in pairs(map) do
    list[#list + 1] = key
  end
  table.sort(list)
  return table.concat(list, ', ')
end

--- Answer a setting that must be one of the keys of a table.
--- @param value string|nil Setting value
--- @param allowed table<string, any> Allowed values, as keys
--- @param default string Value when the setting is nil
--- @param what string Setting name, for the message
--- @return string
local function choice(value, allowed, default, what)
  if value == nil then
    return default
  end
  assert(allowed[value] ~= nil, string.format('unknown %s "%s"; use %s.', what, tostring(value), names(allowed)))
  return value
end

--- Add states to the `data-state` of a slide, after the states it has, once each.
--- @param attr pandoc.Attr Attribute set of the slide heading
--- @param state string States, separated by spaces
function M.add_state(attr, state)
  local list, seen = {}, {}
  for name in ((attr.attributes['data-state'] or '') .. ' ' .. state):gmatch('%S+') do
    if not seen[name] then
      seen[name] = true
      list[#list + 1] = name
    end
  end
  attr.attributes['data-state'] = table.concat(list, ' ')
end

--- Move the `state` that the author sets on a slide into its `data-state`.
--- Pandoc writes both as `data-state`, and the browser keeps the first one.
--- @param attr pandoc.Attr Attribute set of the slide heading
function M.merge_state(attr)
  local own = attr.attributes.state
  if own == nil then
    return
  end
  attr.attributes.state = nil
  local added = attr.attributes['data-state']
  attr.attributes['data-state'] = nil
  M.add_state(attr, own .. ' ' .. (added or ''))
end

--- Answer whether the author painted the background of a slide. A modifier,
--- such as `background-transition` or `background-opacity`, paints nothing.
--- @param attr pandoc.Attr Attribute set
--- @return boolean
local function has_background(attr)
  for _, name in ipairs(BACKGROUND_PAINTS) do
    if attr.attributes[name] ~= nil or attr.attributes['data-' .. name] ~= nil then
      return true
    end
  end
  return false
end

--- Add classes and attributes to an attribute set, after the `state` that
--- the author set. A background attribute is left out when the author set a
--- background on the slide. The attributes are added in the order of their
--- names, so the output is the same at each render.
--- @param attr pandoc.Attr Attribute set
--- @param classes string[] Classes
--- @param attributes table<string, string> Attributes; `data-state` adds states
function M.extend_attr(attr, classes, attributes)
  M.merge_state(attr)
  local author_background = has_background(attr)
  for _, class in ipairs(classes) do
    if not attr.classes:includes(class) then
      attr.classes:insert(class)
    end
  end
  local keys = {}
  for key in pairs(attributes) do
    keys[#keys + 1] = key
  end
  table.sort(keys)
  for _, key in ipairs(keys) do
    local value = attributes[key]
    if key == 'data-state' then
      M.add_state(attr, value)
    elseif not (author_background and key:match('^background')) then
      attr.attributes[key] = value
    end
  end
end

--- Answer whether a heading starts a section slide: a level-1 heading, when
--- the slides are deeper. With `slide-level: 1`, a level-1 heading starts a
--- content slide.
--- @param header pandoc.Header Heading
--- @param slide_level integer Slide level of the deck
--- @return boolean
function M.is_section(header, slide_level)
  return header.level == 1 and slide_level >= 2
end

--- Answer the text of a section number.
--- @param number integer Section number
--- @param settings { show: boolean|nil, style: string|nil }|nil `show` defaults to true, `style` to `decimal` (`padded` gives two digits)
--- @return string|nil Number, or nil when the deck shows no section numbers
function M.section_number(number, settings)
  settings = settings or {}
  if settings.show == false then
    return nil
  end
  local style = choice(settings.style, M.NUMBER_STYLES, 'decimal', 'section number style')
  return string.format(M.NUMBER_STYLES[style], number)
end

--- Answer the class that shrinks a long title or section title.
--- @param title any Title: inlines, metadata or a string
--- @param settings { kind: 'title'|'section'|nil, limit: integer|nil }|nil `limit` replaces the length of the kind
--- @return string|nil Class, or nil when the title is short
function M.long_title(title, settings)
  settings = settings or {}
  if title == nil then
    return nil
  end
  local kind = choice(settings.kind, M.LONG_LIMITS, 'title', 'title kind')
  local limit = settings.limit or M.LONG_LIMITS[kind]
  local text = type(title) == 'string' and title or pandoc.utils.stringify(title)
  if (utf8.len(text) or #text) > limit then
    return M.LONG_CLASS
  end
  return nil
end

--- Answer the classes and attributes of a slide on a background of the
--- title and section slides.
--- @param background string `flat` or `ground`
--- @param dark boolean Whether the background is dark
--- @return string[] classes
--- @return table<string, string> attributes
local function background_attr(background, dark)
  local classes = { M.MOTIF_CLASS, M.BACKGROUND_CLASSES[background] }
  local attributes = {}
  if background == 'ground' or dark then
    classes[#classes + 1] = M.DARK_BACKGROUND_CLASS
    attributes['data-state'] = M.DARK_STATE
  end
  return classes, attributes
end

--- Mark a slide that the author sets to the dark scheme: Reveal.js and
--- Quarto read its background as dark, and the frame of the deck follows.
--- @param attr pandoc.Attr Attribute set of the slide heading
--- @param settings { paper: string|nil }|nil `paper`: background colour of the dark slide, unless the author set one
function M.dark_slide(attr, settings)
  settings = settings or {}
  local attributes = { ['data-state'] = M.DARK_STATE }
  if settings.paper ~= nil then
    attributes['background-color'] = settings.paper
  end
  M.extend_attr(attr, { M.DARK_BACKGROUND_CLASS }, attributes)
end

--- Turn a level-1 heading into a section slide: its classes, its state, the
--- long title class, and its number after it.
--- @param header pandoc.Header Level-1 heading
--- @param index integer Number of the section, counted by the caller over the numbered sections
--- @param settings { background: 'flat'|'ground'|nil, dark: boolean|nil, number: { show: boolean|nil, style: string|nil }|nil }|nil `dark`: the flat background is dark
--- @return pandoc.Blocks Heading, then the number when the heading is numbered and numbers show
function M.section_slide(header, index, settings)
  settings = settings or {}
  local background = choice(settings.background, M.BACKGROUND_CLASSES, 'flat', 'section background')
  local dark = settings.dark == true or header.classes:includes(M.DARK_CLASS)
  local classes, attributes = background_attr(background, dark)
  table.insert(classes, 1, M.SECTION_CLASS)
  local long = M.long_title(header.content, { kind = 'section' })
  if long ~= nil then
    classes[#classes + 1] = long
  end
  M.extend_attr(header.attr, classes, attributes)
  local blocks = pandoc.Blocks({ header })
  if not header.classes:includes('unnumbered') then
    local number = M.section_number(index, settings.number)
    if number ~= nil then
      blocks:insert(pandoc.Div(pandoc.Plain(pandoc.Str(number)), { class = 'kit-section-number', ['aria-hidden'] = 'true' }))
    end
  end
  return blocks
end

--- Answer whether a slot names a field, alone or in a list.
--- @param slot table Slot from `slots.furniture`
--- @param name string Field name
--- @return boolean
local function names_field(slot, name)
  if slot.kind == 'field' then
    return slot.value == name
  end
  if slot.kind == 'fields' then
    for _, field in ipairs(slot.value) do
      if field == name then
        return true
      end
    end
  end
  return false
end

--- Answer the content of one footer field: `page` and `chapter` are empty,
--- as the slide number of Reveal.js sits at the end of the right slot, and
--- `logo` is the logo HTML.
--- @param name string Field name
--- @param logo string|nil Logo HTML
--- @param resolve fun(slot: table): pandoc.Inlines Resolver of the other fields
--- @return pandoc.Inlines
local function footer_field(name, logo, resolve)
  if name == 'page' or name == 'chapter' then
    return pandoc.Inlines({})
  end
  if name == 'logo' then
    if logo == nil or logo == '' then
      return pandoc.Inlines({})
    end
    return pandoc.Inlines({ pandoc.RawInline('html', '<span class="kit-footer-logo">' .. logo .. '</span>') })
  end
  return pandoc.Inlines(resolve({ kind = 'field', value = name }))
end

--- Answer the content of one footer slot.
--- @param slot table Slot from `slots.furniture`
--- @param logo string|nil Logo HTML
--- @param resolve fun(slot: table): pandoc.Inlines Resolver of the slots
--- @return pandoc.Inlines
local function slot_content(slot, logo, resolve)
  if slot.kind == 'field' then
    return footer_field(slot.value, logo, resolve)
  end
  if slot.kind == 'fields' then
    local content = pandoc.Inlines({})
    for _, name in ipairs(slot.value) do
      local part = footer_field(name, logo, resolve)
      if #part > 0 then
        if #content > 0 then
          content:insert(pandoc.Space())
        end
        content:extend(part)
      end
    end
    return content
  end
  if slot.kind == 'text' then
    return pandoc.Inlines(slot.value)
  end
  return pandoc.Inlines({})
end

--- Answer the three footer slots of a deck, as spans. The slots sit in one
--- row with no script that measures them: the side slots are at the edges and
--- the centre slot in the flow. Reveal.js draws the slide number outside the
--- footer, at the right edge, so a right slot that names `page` keeps room
--- for it at its end.
--- @param furniture { footer: { left: table, centre: table, right: table } } Slots from `slots.furniture`
--- @param logo string|nil Logo HTML, the light and the dark image, for the `logo` field
--- @param settings { resolve: fun(slot: table): pandoc.Inlines, own: pandoc.Inlines|nil, number: boolean|nil } `resolve`: content of a slot that is not `page`, `chapter` or `logo`; `own`: the footer text of the author, which takes the centre slot; `number`: Reveal.js draws the slide number (default true)
--- @return pandoc.Inlines slots Three spans
--- @return boolean page Whether the right slot names `page`
function M.footer(furniture, logo, settings)
  assert(type(settings) == 'table' and type(settings.resolve) == 'function',
    'deck.footer: give settings.resolve, the function that answers the content of a slot.')
  local footer = furniture.footer
  local page = names_field(footer.right, 'page')
  local inlines = pandoc.Inlines({})
  for _, name in ipairs(M.SLOTS) do
    local slot = footer[name]
    if name == 'centre' and settings.own ~= nil and #settings.own > 0 then
      slot = { kind = 'text', value = settings.own }
    end
    local classes = { 'kit-slot', 'kit-slot-' .. name }
    if name == 'right' and page and settings.number ~= false then
      classes[#classes + 1] = 'kit-slot-page'
    end
    inlines:insert(pandoc.Span(slot_content(slot, logo, settings.resolve), { class = table.concat(classes, ' ') }))
  end
  return inlines, page
end

--- Answer a metadata string, or nil for an empty value.
--- @param value any
--- @return string|nil
local function text_of(value)
  if value == nil then
    return nil
  end
  local text = type(value) == 'string' and value or pandoc.utils.stringify(value)
  return text ~= '' and text or nil
end

--- Answer inlines as metadata, or nil when empty.
--- @param value any Inlines, metadata or a string
--- @return pandoc.MetaInlines|nil
local function meta_inlines(value)
  if value == nil then
    return nil
  end
  local inlines = pandoc.Inlines(value)
  if #inlines == 0 then
    return nil
  end
  return pandoc.MetaInlines(inlines)
end

--- Answer a text that the title slide partial puts in an HTML attribute, as
--- raw HTML with `&`, `<`, `>` and the quotes escaped. Pandoc escapes a
--- metadata string for the text of an element, which leaves `"` as it is,
--- so a quote would end the attribute.
--- @param text string
--- @return pandoc.MetaInlines
local function attribute_meta(text)
  local escaped = text:gsub('[&<>"\']', {
    ['&'] = '&amp;', ['<'] = '&lt;', ['>'] = '&gt;', ['"'] = '&quot;', ["'"] = '&#39;',
  })
  return pandoc.MetaInlines({ pandoc.RawInline('html', escaped) })
end

--- @type string[] Author marks, in order, with the label of each.
local MARKS = { 'corresponding', 'equal', 'deceased' }

--- Answer one author of the title slide as metadata. Each affiliation is a
--- map with its `name` and, when it has one, its `url`. The `compact` level
--- keeps the name, the degrees, the first affiliation and the photo; the
--- `full` level adds every affiliation, the ORCID link, the marks and the
--- email.
--- @param author KitAuthor Author from `authors.collect`
--- @param index integer Position of the author
--- @param full boolean Level of detail
--- @param ctx KitContext
--- @return table Metadata map
local function author_meta(author, index, full, ctx)
  local item = {
    index = pandoc.MetaString(tostring(index)),
    name = pandoc.MetaString(author.name),
  }
  if text_of(author.degrees) then
    item.degrees = pandoc.MetaString(text_of(author.degrees))
  end
  if text_of(author.photo) then
    item.photo = attribute_meta(author.photo)
    item['photo-alt'] = attribute_meta(text_of(author.photo_alt) or '')
  end
  local affiliations = {}
  for position, affiliation in ipairs(author.affiliations or {}) do
    if position > 1 and not full then
      break
    end
    if text_of(affiliation.name) then
      affiliations[#affiliations + 1] = {
        name = pandoc.MetaString(text_of(affiliation.name)),
        url = text_of(affiliation.url) and attribute_meta(text_of(affiliation.url)) or nil,
      }
    end
  end
  if #affiliations > 0 then
    item.affiliations = affiliations
  end
  if not full then
    return item
  end
  if text_of(author.url) then
    item.url = attribute_meta(text_of(author.url))
  end
  if text_of(author.email) then
    item.email = attribute_meta(text_of(author.email))
  end
  if text_of(author.orcid) then
    item.orcid = attribute_meta(text_of(author.orcid))
    item['orcid-label'] = attribute_meta((ctx.label('kit-author-orcid-profile'):gsub('{name}', function()
      return author.name
    end)))
  end
  local marks = {}
  for _, mark in ipairs(MARKS) do
    if author.marks and author.marks[mark] then
      marks[#marks + 1] = pandoc.MetaString(ctx.label('kit-author-' .. mark))
    end
  end
  if #marks > 0 then
    item.marks = marks
  end
  return item
end

--- Write the `kit-title-slide` metadata that the title slide partial reads,
--- and give the title slide its state: no footer, no slide number, and the
--- dark frame on the `ground` background.
--- Keys: `kicker`, `rights` (inlines or absent), `background` (`flat` or
--- `ground`), `authors` (`full` or `compact`), `long` (true for a long
--- title), `ground` and `full` (the same choices as switches, for the
--- template), `people` (authors), `logo` (HTML), `duration` (`label` and
--- `value`).
--- @param meta table Document metadata; reads `title`, and writes `kit-title-slide` and `title-slide-attributes`
--- @param settings { kicker: any, rights: any, background: 'flat'|'ground'|nil, authors: 'full'|'compact'|nil, people: KitAuthor[]|nil, logo: string|nil, duration: { label: string, value: string }|nil, limit: integer|nil }|nil
--- @param ctx KitContext
--- @return table meta Metadata
function M.title_slide(meta, settings, ctx)
  settings = settings or {}
  local ok, background = pcall(choice, settings.background, M.BACKGROUND_CLASSES, 'flat', 'title slide background')
  if not ok then
    ctx.stop(background)
  end
  local level
  ok, level = pcall(choice, settings.authors, { full = true, compact = true }, 'full', 'title slide authors level')
  if not ok then
    ctx.stop(level)
  end
  local full = level == 'full'
  local data = {
    background = pandoc.MetaString(background),
    authors = pandoc.MetaString(level),
    ground = background == 'ground',
    full = full,
    long = M.long_title(meta.title, { kind = 'title', limit = settings.limit }) ~= nil,
  }
  data.kicker = meta_inlines(settings.kicker)
  data.rights = meta_inlines(settings.rights)
  if text_of(settings.logo) then
    data.logo = pandoc.MetaBlocks({ pandoc.RawBlock('html', settings.logo) })
  end
  if settings.duration ~= nil and text_of(settings.duration.value) then
    data.duration = {
      label = pandoc.MetaString(text_of(settings.duration.label) or ''),
      value = pandoc.MetaString(text_of(settings.duration.value)),
    }
  end
  local people = {}
  for index, author in ipairs(settings.people or {}) do
    people[#people + 1] = author_meta(author, index, full, ctx)
  end
  if #people > 0 then
    data.people = people
  end
  meta['kit-title-slide'] = data

  local attributes = meta['title-slide-attributes'] or {}
  local states = attributes['data-state'] and pandoc.utils.stringify(attributes['data-state']) or ''
  local attr = pandoc.Attr('', {}, { ['data-state'] = states ~= '' and states or nil })
  M.add_state(attr, M.BARE_STATE .. (background == 'ground' and (' ' .. M.DARK_STATE) or ''))
  attributes['data-state'] = attr.attributes['data-state']
  attributes['data-footer'] = 'false'
  meta['title-slide-attributes'] = attributes
  return meta
end

return M
