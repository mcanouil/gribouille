--- @module "deck"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Slide types of a Reveal.js deck
--- @description Marks the dark slides and the section slides, merges the
--- `state` of the author into `data-state`, numbers the section slides,
--- shrinks long titles, fills the three footer slots with no script that
--- measures them, and writes the `kit-title-slide` metadata that
--- `title-slide.html` reads.
--- The colours, the ground gradient and the motif come from
--- `deck.scss`, which keys on the classes set here.
--- Every option reaches this module in a `settings` table from the glue.

local loader = dofile((debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './') .. 'loader.lua')
local str = loader.vendor('string')
local slots = loader.common('slots')
local text_of = loader.common('context').text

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

--- Classes of a division that shows nothing on the slide it follows: speaker
--- notes, the footer of the slide, and what Quarto adds at the end of a deck.
--- @type table<string, boolean>
local OFF_SLIDE_CLASSES = { notes = true, footer = true, hidden = true, ['quarto-auto-generated-content'] = true }

--- Answer whether a block that follows a heading shows on the slide of the
--- heading. A horizontal rule does not: it starts the next slide.
--- @param block pandoc.Block
--- @return boolean
function M.shows_on_slide(block)
  if block.t == 'HorizontalRule' then
    return false
  end
  return block.t ~= 'Div' or block.classes:find_if(function(class) return OFF_SLIDE_CLASSES[class] end) == nil
end

--- Answer the heading that ends a deck with no content on its slide, or nil.
--- @param blocks pandoc.Blocks Blocks of the deck
--- @return pandoc.Header|nil
function M.last_bare_heading(blocks)
  for index = #blocks, 1, -1 do
    local block = blocks[index]
    if block.t == 'Header' then
      return block
    elseif block.t == 'HorizontalRule' or M.shows_on_slide(block) then
      return nil
    end
  end
  return nil
end

--- Answer the blocks that put the bibliography of a deck on a slide that ends
--- the deck. A bare slide or section heading at the end of the deck keeps its
--- title for the bibliography, so the answer is the `refs` division alone. The
--- answer is empty when the deck has a `refs` division or no reference to list.
--- @param doc pandoc.Pandoc
--- @param title string Title of the slide
--- @param id string Identifier of the slide
--- @param slide_level integer Slide level of the deck
--- @return pandoc.Blocks
function M.references_slide(doc, title, id, slide_level)
  local has_refs = false
  doc:walk({
    Div = function(div) has_refs = has_refs or div.identifier == 'refs' end,
  })
  if has_refs or text_of(doc.meta['suppress-bibliography']) == 'true' or #pandoc.utils.references(doc) == 0 then
    return pandoc.Blocks({})
  end
  local refs = pandoc.Div({}, { id = 'refs' })
  local last = M.last_bare_heading(doc.blocks)
  if last ~= nil and last.level <= slide_level then
    return pandoc.Blocks({ refs })
  end
  return pandoc.Blocks({ pandoc.Header(slide_level, title, pandoc.Attr(id, { 'unnumbered', 'unlisted' })), refs })
end

--- Answer the heading of the slide that takes the bibliography of a section.
--- Quarto shrinks the slide that holds the `refs` division, so a division that
--- follows a section heading gets a slide of its own, with the title of the
--- section. The glue inserts the heading before the division.
--- @param block pandoc.Block Block that the glue visits
--- @param open_section pandoc.Header|nil Section heading whose slide is still open, nil on another slide
--- @param slide_level integer Slide level of the deck
--- @return pandoc.Header|nil Heading, or nil when the block needs none
function M.references_after_section(block, open_section, slide_level)
  if open_section == nil or block.t ~= 'Div' or block.identifier ~= 'refs' then
    return nil
  end
  return pandoc.Header(slide_level, open_section.content:clone(),
    pandoc.Attr(open_section.identifier .. '-list', { 'unnumbered', 'unlisted' }))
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

--- Answer the content of one footer slot. A slot with a logo and other
--- content keeps the other content in a `kit-slot-text` span, so that only
--- that text wraps or is cut short when the slot is full, and the logo always shows.
--- @param slot table Slot from `slots.furniture`
--- @param logo string|nil Logo HTML
--- @param resolve fun(slot: table): pandoc.Inlines Resolver of the slots
--- @param numbered boolean|nil The slot holds the slide number of a PDF export, so its text is kept apart even with no logo
--- @return pandoc.Inlines
--- @return boolean split Whether the text and the logo are apart
local function slot_content(slot, logo, resolve, numbered)
  if slot.kind == 'field' then
    return footer_field(slot.value, logo, resolve), false
  end
  if slot.kind == 'fields' then
    local content = slots.content(slot, function(field)
      return field.value == 'logo' and pandoc.Inlines({}) or footer_field(field.value, logo, resolve)
    end)
    local marks = slots.slot_names(slot, 'logo') and footer_field('logo', logo, resolve) or pandoc.Inlines({})
    if #content > 0 and (#marks > 0 or numbered) then
      return pandoc.Inlines({
        pandoc.Span(content, { class = 'kit-slot-text' }),
        pandoc.Space(),
      }):extend(marks), true
    end
    return content:extend(marks), false
  end
  if slot.kind == 'text' then
    return pandoc.Inlines(slot.value), false
  end
  return pandoc.Inlines({}), false
end

--- @type table<KitContext, table<string, boolean>> Slots that `warn_page` has named, by context.
local warned = setmetatable({}, { __mode = 'k' })

--- Warn that a slot other than the right one names `page`, once for each
--- slot, because each slide with its own footer resolves the slots again.
--- @param name string Slot name
--- @param ctx KitContext
local function warn_page(name, ctx)
  warned[ctx] = warned[ctx] or {}
  if warned[ctx][name] then
    return
  end
  warned[ctx][name] = true
  ctx.warn(string.format('footer.%s names page, but a deck shows the slide number at the right only, so it is left out; '
    .. 'move page to footer.right.', name))
end

--- Answer the three footer slots of a deck, as spans. The slots share one
--- row with no script that measures them: the centre slot in the middle and
--- the side slots in the rest, each on up to two lines. Reveal.js draws the
--- slide number outside the footer, at the right edge, so a right slot that
--- names `page` keeps room for it at its end, and keeps its text in a
--- `kit-slot-text` span, apart from the number that a PDF export moves in.
--- The glue puts the slots in a `kit-footer-row` span inside the footer:
--- `deck.scss` lays that row out as the grid, because Quarto sets the
--- `display` of the footer inline at each slide change.
--- @param furniture { footer: { left: table, centre: table, right: table } } Slots from `slots.furniture`
--- @param logo string|nil Logo HTML, the light and the dark image, for the `logo` field
--- @param settings { resolve: fun(slot: table): pandoc.Inlines, own: pandoc.Inlines|nil, number: boolean|nil } `resolve`: content of a slot that is not `page`, `chapter` or `logo`; `own`: the footer text of the author, which takes the centre slot; `number`: Reveal.js draws the slide number (default true)
--- @param ctx KitContext Warns when `page` is in the left or the centre slot
--- @return pandoc.Inlines slots Three spans
--- @return boolean page Whether the right slot names `page`
function M.footer(furniture, logo, settings, ctx)
  assert(type(settings) == 'table' and type(settings.resolve) == 'function',
    'deck.footer: give settings.resolve, the function that answers the content of a slot.')
  local footer = furniture.footer
  local page = slots.slot_names(footer.right, 'page')
  local inlines = pandoc.Inlines({})
  for _, name in ipairs(M.SLOTS) do
    local slot = footer[name]
    if name == 'centre' and settings.own ~= nil and #settings.own > 0 then
      slot = { kind = 'text', value = settings.own }
    end
    if name ~= 'right' and settings.number ~= false and slots.slot_names(slot, 'page') then
      warn_page(name, ctx)
    end
    local classes = { 'kit-slot', 'kit-slot-' .. name }
    local numbered = name == 'right' and page and settings.number ~= false
    local content, split = slot_content(slot, logo, settings.resolve, numbered)
    if split then
      classes[#classes + 1] = 'kit-slot-split'
    end
    if numbered then
      classes[#classes + 1] = 'kit-slot-page'
    end
    inlines:insert(pandoc.Span(content, { class = table.concat(classes, ' ') }))
  end
  return inlines, page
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
  return pandoc.MetaInlines({ pandoc.RawInline('html', str.escape_html(text)) })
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
