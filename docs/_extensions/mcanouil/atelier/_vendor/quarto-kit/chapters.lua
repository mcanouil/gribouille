--- @module "chapters"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Chapters, parts and report switches of a Typst document
--- @description Marks the level-1 headings of a Typst document for the
--- chapter functions of `typst/toc.typ`.
--- A level-1 heading inside a container, such as a callout or a div with an
--- identifier, gets `bookmarked: true`: Typst allows no page break inside a
--- container, so that heading starts no chapter page. It also gets no number
--- and no contents entry, so the chapters around it keep their numbers.
--- A top-level level-1 heading gets the call that ends its chapter page, and
--- the introduction line of its divider.
--- A `.part` heading, or the part block that Quarto wraps around a book part
--- heading, starts a part divider.
--- The appendices of a book restart the heading counter and number as A.1.
--- The module also reads the report layout as five switches, and the depth of
--- the chapter contents.

local M = {}

--- @type string[] Names of the five report switches, in page order.
M.SWITCHES = { 'cover', 'contents', 'dividers', 'chapter_contents', 'closing' }

--- @type table<string, table<string, boolean>> Switches of each named layout.
M.LAYOUTS = {
  full = { cover = true, contents = true, dividers = true, chapter_contents = true, closing = true },
  compact = { cover = false, contents = false, dividers = false, chapter_contents = false, closing = false },
}

--- @type integer Default depth of the chapter contents.
M.DEFAULT_TOC_DEPTH = 2

--- @type string Class that marks a top-level level-1 heading as nested.
M.NESTED_CLASS = 'kit-nested'

--- @type string Class that marks a level-1 heading as a book part.
M.PART_CLASS = 'part'

--- @type string Class of the block that Quarto wraps around a book part heading.
M.BOOK_PART_CLASS = 'quarto-book-part'

--- @type string Pattern of the marker that Quarto writes before each book item.
local BOOK_MARKER = '^<!%-%- quarto%-file%-metadata: ([^ ]+) %-%->$'

--- @type string Typst code that starts the appendices of a book.
local APPENDIX_START = table.concat({
  '#counter(heading).update(0)',
  '#kit-part.update("appendix")',
  '#set heading(numbering: "A.1")',
}, '\n')

--- @type table<string, boolean> Abbreviations that end with a full stop but not a sentence, in lower case.
M.ABBREVIATIONS = {
  ['e.g.'] = true, ['i.e.'] = true, ['etc.'] = true, ['cf.'] = true, ['vs.'] = true, ['al.'] = true,
  ['fig.'] = true, ['figs.'] = true, ['eq.'] = true, ['eqs.'] = true, ['no.'] = true, ['approx.'] = true,
  ['dr.'] = true, ['mr.'] = true, ['mrs.'] = true, ['ms.'] = true, ['prof.'] = true, ['st.'] = true,
}

--- Answer whether a block is a level-1 heading.
--- @param block pandoc.Block
--- @return boolean
local function is_chapter(block)
  return block.t == 'Header' and block.level == 1
end

--- Answer a level-1 heading between the raw blocks that set `bookmarked: true`,
--- no numbering and no contents entry on it. An `unlisted` heading has no
--- chapter page, so it stays as it is.
--- @param header pandoc.Header
--- @return pandoc.Blocks|nil Blocks, or nil to keep the heading
local function nested(header)
  if header.classes:includes('unlisted') then
    return nil
  end
  return pandoc.Blocks({
    pandoc.RawBlock('typst', '#[#set heading(bookmarked: true, numbering: none, outlined: false)'),
    header,
    pandoc.RawBlock('typst', ']'),
  })
end

--- @type table Filter that marks each level-1 heading as nested.
local NESTED = {
  Header = function(header)
    if header.level == 1 then
      return nested(header)
    end
  end,
}

--- Mark each level-1 heading inside a block as nested, and each top-level
--- level-1 heading with the `kit-nested` class.
--- A nested heading gets `bookmarked: true`, which the chapter functions of
--- `typst/toc.typ` read: it starts no chapter page, no running title names it,
--- and no chapter contents stop at it. It has no number and no contents entry.
--- @param blocks pandoc.Blocks Top-level blocks of the document
--- @return pandoc.Blocks Blocks
function M.mark_nested(blocks)
  local result = pandoc.Blocks({})
  for _, block in ipairs(blocks) do
    if is_chapter(block) and block.classes:includes(M.NESTED_CLASS) then
      result:extend(nested(block) or { block })
    elseif is_chapter(block) then
      result:insert(block)
    else
      result:insert(block:walk(NESTED))
    end
  end
  return result
end

--- Answer a part heading: unnumbered, with the state update before it that
--- tells the template that the next level-1 heading is a part.
--- @param header pandoc.Header
--- @return pandoc.Blocks
local function part(header)
  if not header.classes:includes('unnumbered') then
    header.classes:insert('unnumbered')
  end
  if not header.classes:includes(M.PART_CLASS) then
    header.classes:insert(M.PART_CLASS)
  end
  return pandoc.Blocks({ pandoc.RawBlock('typst', '#kit-part-next.update(true)'), header })
end

--- Mark the book parts of the top level: a level-1 heading with the `.part`
--- class, and the level-1 heading of the part block that Quarto wraps around
--- a book part.
--- The part block goes, so that its heading sits at the top level, where a
--- page break is allowed.
--- @param blocks pandoc.Blocks Top-level blocks of the document
--- @return pandoc.Blocks Blocks
function M.mark_parts(blocks)
  local result = pandoc.Blocks({})
  for _, block in ipairs(blocks) do
    if is_chapter(block) and block.classes:includes(M.PART_CLASS) then
      result:extend(part(block))
    elseif block.t == 'Div' and block.classes:includes(M.BOOK_PART_CLASS) then
      for _, inner in ipairs(block.content) do
        if is_chapter(inner) then
          result:extend(part(inner))
        else
          result:insert(inner)
        end
      end
    else
      result:insert(block)
    end
  end
  return result
end

--- Answer the type of the book item that a marker block announces.
--- Upstream: none filed (filters have no API for the type of a book item)
--- Remove when: Quarto gives filters the type of a book item.
--- @param block pandoc.Block
--- @return string|nil `bookItemType`, or nil when the block is not a marker
local function book_item_type(block)
  if block.t ~= 'RawBlock' or block.format ~= 'html' then
    return nil
  end
  local encoded = block.text:match(BOOK_MARKER)
  if encoded == nil then
    return nil
  end
  return quarto.json.decode(quarto.base64.decode(encoded)).bookItemType
end

--- Answer the type of the book item that a block holds: the marker itself, or
--- the part divider that Quarto wraps around it.
--- @param block pandoc.Block
--- @return string|nil `bookItemType`, or nil for no marker
local function item_type(block)
  local blocks = block.t == 'Div' and block.content or { block }
  for _, inner in ipairs(blocks) do
    local kind = book_item_type(inner)
    if kind ~= nil then
      return kind
    end
  end
  return nil
end

--- Start the appendices of a Typst book at its first appendix item: the
--- heading counter restarts, the numbering is A.1, and the `kit-part` state
--- names the kind. The start goes inside the part divider that Quarto wraps
--- around the marker, when there is one, so that it comes after the blocks
--- that typst-extras puts before the divider to end a supplementary part,
--- which restore the heading counter. Run it before typst-extras.
--- @param blocks pandoc.Blocks Top-level blocks of the document
--- @return pandoc.Blocks|nil Blocks, or nil when the document is not a book
function M.number_appendices(blocks)
  local result = pandoc.Blocks({})
  local is_book, started = false, false
  for _, block in ipairs(blocks) do
    local kind = item_type(block)
    is_book = is_book or kind ~= nil
    if kind == 'appendix' and not started then
      started = true
      local start = pandoc.RawBlock('typst', APPENDIX_START)
      if block.t == 'Div' then
        block.content:insert(1, start)
      else
        result:insert(start)
      end
    end
    result:insert(block)
  end
  return is_book and result or nil
end

--- Answer whether a string ends a sentence: it ends with a full stop, a
--- question mark or an exclamation mark, and it is not an abbreviation or
--- initials, such as "U.S.".
--- @param text string
--- @return boolean
local function ends_sentence(text)
  if not text:match('[.?!]$') then
    return false
  end
  local word = text:gsub('^[%(%[\'"]+', ''):lower()
  local initials = word:match('^%a%.%a') ~= nil and word:gsub('%a%.', '') == ''
  return not (M.ABBREVIATIONS[word] or initials)
end

--- @type table<string, boolean> Inlines whose text can hold the end of a sentence.
local MARKS = {
  Emph = true, Strong = true, Underline = true, Strikeout = true, SmallCaps = true, Span = true, Link = true,
}

--- Answer the inlines up to the end of the first sentence, which can be inside
--- emphasis or another mark.
--- @param inlines pandoc.Inlines
--- @return pandoc.Inlines sentence
--- @return boolean ended Whether the sentence ends in these inlines
local function first_sentence(inlines)
  local sentence = pandoc.Inlines({})
  for _, inline in ipairs(inlines) do
    local ended = inline.t == 'Str' and ends_sentence(inline.text)
    if MARKS[inline.t] then
      inline.content, ended = first_sentence(inline.content)
    end
    sentence:insert(inline)
    if ended then
      return sentence, true
    end
  end
  return sentence, false
end

--- Answer inlines that can print a second time: with no note, which would
--- print twice, and no identifier, which Typst accepts only once.
--- @param inlines pandoc.Inlines
--- @return pandoc.Inlines Copy
local function repeatable(inlines)
  return inlines:walk({
    Note = function()
      return {}
    end,
    Inline = function(inline)
      if inline.attr ~= nil then
        inline.identifier = ''
        return inline
      end
    end,
  })
end

--- Answer the introduction line of the chapter whose heading is `blocks[index]`:
--- its `description` attribute, or else the first sentence of its first
--- paragraph before the next heading.
--- The paragraph stays in the body, with its notes and identifiers.
--- @param blocks pandoc.Blocks Top-level blocks
--- @param index integer Index of the chapter heading
--- @return pandoc.Inlines|nil Inlines, or nil when the chapter has neither
function M.intro(blocks, index)
  local description = blocks[index].attributes.description
  if description ~= nil and description ~= '' then
    return pandoc.Inlines(description)
  end
  for position = index + 1, #blocks do
    local block = blocks[position]
    if block.t == 'Header' then
      return nil
    end
    if block.t == 'Para' then
      local sentence = first_sentence(repeatable(block.content))
      return pandoc.utils.stringify(sentence) ~= '' and sentence or nil
    end
  end
  return nil
end

--- Answer inlines as Typst markup, with no white space around it.
--- @param inlines pandoc.Inlines
--- @return string Markup
local function typst_markup(inlines)
  local markup = pandoc.write(pandoc.Pandoc({ pandoc.Plain(inlines) }), 'typst')
  return (markup:gsub('^%s+', ''):gsub('%s+$', ''))
end

--- Follow each top-level level-1 heading with the call that ends its chapter
--- page, `#kit-chapter-end()`, and put the introduction line of a chapter
--- before its heading, for its divider.
--- A heading with the `kit-nested` class, or a part heading, gets no
--- introduction line; a nested heading gets no call.
--- Run it after `mark_parts` and `mark_nested`.
--- @param blocks pandoc.Blocks Top-level blocks of the document
--- @param settings { intro: boolean }|nil `intro` (default true) writes the introduction lines
--- @return pandoc.Blocks Blocks
function M.mark_chapters(blocks, settings)
  local with_intro = not (settings ~= nil and settings.intro == false)
  local result = pandoc.Blocks({})
  for index, block in ipairs(blocks) do
    local chapter = is_chapter(block) and not block.classes:includes(M.NESTED_CLASS)
    local intro = nil
    if chapter and with_intro and not block.classes:includes(M.PART_CLASS) then
      intro = M.intro(blocks, index)
    end
    if intro ~= nil then
      result:insert(pandoc.RawBlock('typst', '#kit-chapter-intro.update([' .. typst_markup(intro) .. '])'))
    end
    result:insert(block)
    if chapter then
      result:insert(pandoc.RawBlock('typst', '#kit-chapter-end()'))
    end
  end
  return result
end

--- Answer the five report switches of a layout.
--- `full` turns the five on, `compact` turns the five off, and a table sets
--- each switch by name; a missing switch is off.
--- A switch that is not a boolean warns and is off.
--- @param layout string|table|nil `full`, `compact`, a table of switches, or nil for all off
--- @param ctx KitContext
--- @return { cover: boolean, contents: boolean, dividers: boolean, chapter_contents: boolean, closing: boolean }
function M.switches(layout, ctx)
  local result = {}
  if type(layout) == 'string' then
    local named = M.LAYOUTS[layout]
    if named == nil then
      ctx.stop(string.format('unknown layout "%s"; use full, compact, or a table of the switches %s.',
        layout, table.concat(M.SWITCHES, ', ')))
    end
    for _, name in ipairs(M.SWITCHES) do
      result[name] = named[name]
    end
    return result
  end
  if layout ~= nil and type(layout) ~= 'table' then
    ctx.stop(string.format('layout must be full, compact, or a table of switches, not a %s.', type(layout)))
  end
  local given = layout or {}
  local known = {}
  for _, name in ipairs(M.SWITCHES) do
    known[name] = true
    local value = given[name]
    if value == nil then
      value = given[(name:gsub('_', '-'))]
    end
    if value == nil or type(value) == 'boolean' then
      result[name] = value == true
    else
      ctx.warn(string.format('the layout switch %s must be true or false, but was "%s", so it is off.',
        name:gsub('_', '-'), tostring(value)))
      result[name] = false
    end
  end
  for key in pairs(given) do
    if not known[(tostring(key):gsub('-', '_'))] then
      ctx.warn(string.format('unknown layout switch "%s" is ignored; use %s.',
        tostring(key), (table.concat(M.SWITCHES, ', '):gsub('_', '-'))))
    end
  end
  return result
end

--- Answer the depth of the chapter contents: how many heading levels under
--- the chapter its contents page lists, from `chapter-toc-depth`.
--- @param settings table|nil Settings, with `chapter-toc-depth`
--- @param ctx KitContext
--- @return integer Depth
function M.toc_depth(settings, ctx)
  local value = settings and settings['chapter-toc-depth']
  if value == nil then
    return M.DEFAULT_TOC_DEPTH
  end
  local depth = tonumber(tostring(value))
  if depth == nil or depth < 1 or depth ~= math.floor(depth) then
    ctx.stop(string.format('chapter-toc-depth "%s" is not valid; use a whole number of 1 or more.', tostring(value)))
  end
  return math.tointeger(depth) or depth
end

return M
