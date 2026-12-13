--- @module "chapter-header"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief "In this chapter" list of an HTML report
--- @description An HTML report shows, after each numbered level-1 heading,
--- the list of the sections of its chapter, to a depth under the chapter
--- (label `kit-in-this-chapter`). In a book, each chapter is a page whose title
--- Quarto moves to the title block, so `book` answers the list of the page for
--- the title block instead. Run it after the Quarto filters, when the headings
--- carry their numbers.

local M = {}

--- @type string Class of the span that holds the number of a heading.
local NUMBER_CLASS = 'header-section-number'

--- @class KitChapterEntry
--- @field level integer Level under the chapter, 1 for the first.
--- @field id string Identifier of the heading.
--- @field content pandoc.Inlines Text of the heading.

--- Answer the number of a heading, from the span that Quarto adds.
--- @param block pandoc.Block
--- @return string|nil Number, for example `1.2` or `A.1`
local function number_of(block)
  if block.t ~= 'Header' then
    return nil
  end
  for _, inline in ipairs(block.content) do
    if inline.t == 'Span' and inline.classes:includes(NUMBER_CLASS) then
      return pandoc.utils.stringify(inline)
    end
  end
  return nil
end

--- Answer whether a block opens a numbered chapter.
--- @param block pandoc.Block
--- @return boolean
local function opens_chapter(block)
  return block.t == 'Header' and block.level == 1
    and not block.classes:includes('unnumbered')
    and not block.classes:includes('references')
    and number_of(block) ~= nil
end

--- Escape text for HTML text or an attribute value.
--- @param text string
--- @return string
local function escape_html(text)
  return (text:gsub('&', '&amp;'):gsub('"', '&quot;'):gsub('<', '&lt;'):gsub('>', '&gt;'))
end

--- Answer the HTML of some inlines.
--- @param inlines pandoc.Inlines
--- @return string HTML
local function inline_html(inlines)
  return (pandoc.write(pandoc.Pandoc({ pandoc.Plain(inlines) }), 'html'):gsub('%s+$', ''))
end

--- Check a depth.
--- @param depth any
--- @param ctx KitContext
local function check_depth(depth, ctx)
  if type(depth) ~= 'number' or depth < 1 or depth ~= math.floor(depth) then
    ctx.stop(string.format('the chapter contents depth "%s" is not valid; use a whole number of 1 or more.',
      tostring(depth)))
  end
end

--- Answer the sections of a chapter: the headings after a block, down to a
--- depth under the chapter, until the next heading of the chapter level.
--- @param blocks pandoc.Blocks Document blocks
--- @param from integer Index of the first block after the chapter heading
--- @param chapter_level integer Heading level of the chapter
--- @param depth integer Heading levels under the chapter to list
--- @return KitChapterEntry[]
function M.entries(blocks, from, chapter_level, depth)
  local entries = {}
  for index = from, #blocks do
    local block = blocks[index]
    if block.t == 'Header' then
      if block.level <= chapter_level then
        break
      end
      local level = block.level - chapter_level
      if level <= depth and block.identifier ~= '' then
        entries[#entries + 1] = { level = level, id = block.identifier, content = block.content }
      end
    end
  end
  return entries
end

--- Answer the list of the sections of a chapter, or nil when it has none.
--- In a book page the list is named by its title; after a chapter heading of
--- a single document, by its title and the chapter name, so each list has its
--- own name.
--- @param entries KitChapterEntry[]
--- @param label string Title of the list
--- @param id string Identifier of the title
--- @param chapter_name string|nil Number and title of the chapter, as text
--- @return string|nil HTML
function M.html(entries, label, id, chapter_name)
  if #entries == 0 then
    return nil
  end
  local items = {}
  for _, entry in ipairs(entries) do
    items[#items + 1] = string.format('<li class="kit-chapter-contents-level-%d"><a href="#%s">%s</a></li>',
      entry.level, escape_html(entry.id), inline_html(entry.content))
  end
  local name = chapter_name
    and string.format('aria-label="%s"', escape_html(label .. ', ' .. chapter_name))
    or string.format('aria-labelledby="%s"', escape_html(id))
  return table.concat({
    string.format('<nav class="kit-chapter-contents" %s>', name),
    string.format('<p class="kit-chapter-contents-title" id="%s">%s</p>', escape_html(id), escape_html(label)),
    '<ol>', table.concat(items), '</ol>',
    '</nav>',
  })
end

--- Insert the list of its sections after each numbered level-1 heading of a
--- single document, when the chapter has sections to list.
--- @param blocks pandoc.Blocks Document blocks
--- @param depth integer Heading levels under the chapter to list
--- @param ctx KitContext
--- @return pandoc.Blocks Blocks
function M.insert(blocks, depth, ctx)
  check_depth(depth, ctx)
  local label = ctx.label('kit-in-this-chapter')
  local result = pandoc.Blocks({})
  for index, block in ipairs(blocks) do
    result:insert(block)
    if opens_chapter(block) then
      local html = M.html(M.entries(blocks, index + 1, 1, depth), label,
        'kit-chapter-contents-' .. block.identifier, pandoc.utils.stringify(block.content))
      if html ~= nil then
        result:insert(pandoc.RawBlock('html', html))
      end
    end
  end
  return result
end

--- Answer the kind of a book page: `chapter` when its sections are numbered,
--- `appendix` when they are lettered, nil for a page with numbered level-1
--- headings of its own (a single document) or with no numbered section.
--- @param blocks pandoc.Blocks Document blocks
--- @return 'chapter'|'appendix'|nil
function M.page_kind(blocks)
  for _, block in ipairs(blocks) do
    if block.t == 'Header' and block.level == 1 and number_of(block) ~= nil then
      return nil
    end
  end
  for _, block in ipairs(blocks) do
    local number = number_of(block)
    if number ~= nil then
      return number:match('^%a') and 'appendix' or 'chapter'
    end
  end
  return nil
end

--- Answer the list of a book page for the title block, and the kind of the
--- page, or nil when the page is not a chapter or an appendix.
--- @param blocks pandoc.Blocks Document blocks
--- @param depth integer Heading levels under the chapter to list
--- @param ctx KitContext
--- @return { kind: 'chapter'|'appendix', html: string|nil }|nil
function M.book(blocks, depth, ctx)
  check_depth(depth, ctx)
  local kind = M.page_kind(blocks)
  if kind == nil then
    return nil
  end
  return {
    kind = kind,
    html = M.html(M.entries(blocks, 1, 1, depth), ctx.label('kit-in-this-chapter'), 'kit-chapter-contents'),
  }
end

return M
