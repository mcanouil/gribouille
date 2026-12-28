--- @module "end-matter"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Funding, CRediT table and citation, after the references
--- @description Builds the end matter of a document in one order for every
--- format: the funding from the Quarto `funding` key, the CRediT table from
--- the author roles, then the "cite as" entry from the `citation` key. The
--- entry is the CSL item of the page, formatted with citeproc and the page
--- `csl`, as Quarto builds it for its HTML appendix
--- (`src/quarto-core/attribution/document.ts`). HTML shows Quarto's own
--- citation, so the HTML end matter has no citation part. In Typst, the
--- CRediT table is a call of `kit-credit-table` and the citation is stored in
--- `kit-citation-data` for `kit-citation-section`, from `typst/workshop.typ`,
--- which keep the table frame and the muted "cite as" line of each extension.

local loader = dofile((debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './') .. 'loader.lua')
local authors = loader.common('authors')
local escape = loader.common('escape')
local text_of = loader.common('context').text

local M = {}

--- @type string Id of the CSL item of the page.
local ITEM_ID = 'kit-self'

--- @type string CSL type when `citation.type` is not set, as Quarto's HTML appendix.
local DEFAULT_TYPE = 'webpage'

--- @type table<string, boolean> Keys of `citation` that hold names.
local NAME_KEYS = {}
for _, key in ipairs({
  'author', 'editor', 'chair', 'collection-editor', 'compiler', 'composer',
  'container-author', 'contributor', 'curator', 'director',
  'editorial-director', 'executive-producer', 'guest', 'host', 'interviewer',
  'illustrator', 'narrator', 'organizer', 'original-author', 'performer',
  'producer', 'recipient', 'reviewed-author', 'script-writer',
  'series-creator', 'translator',
}) do
  NAME_KEYS[key] = true
end

--- @type table<string, boolean> Keys of `citation` that hold dates.
local DATE_KEYS = {
  ['issued'] = true,
  ['available-date'] = true,
  ['accessed'] = true,
  ['event-date'] = true,
  ['original-date'] = true,
  ['submitted'] = true,
}

--- @type table<string, string> Keys of `citation` that CSL writes in capitals.
local UPPER_KEYS = { doi = 'DOI', url = 'URL', isbn = 'ISBN', issn = 'ISSN', pmcid = 'PMCID', pmid = 'PMID' }

--- @type table<string, boolean> Keys of `citation` that are not CSL fields.
local SKIP_KEYS = { ['id'] = true, ['pdf-url'] = true, ['abstract-url'] = true, ['eissn'] = true }

--- Answer a metadata value as inlines.
--- @param value any
--- @return pandoc.Inlines
local function to_inlines(value)
  local kind = pandoc.utils.type(value)
  if kind == 'Inlines' then
    return value
  elseif kind == 'Blocks' then
    return pandoc.utils.blocks_to_inlines(value)
  end
  return pandoc.Inlines(text_of(value) or '')
end

--- Answer the text of one funding source or recipient, as Quarto normalises
--- it: `{ text }`, `{ name }` or `{ institution }`.
--- @param entry table
--- @return string
local function funder_text(entry)
  if entry.name ~= nil then
    return authors.name_of(entry)
  elseif entry.institution ~= nil then
    return text_of(entry.institution.name or entry.institution) or ''
  end
  return text_of(entry.text) or ''
end

--- Join the texts of a list of sources or recipients, or answer nil.
--- @param entries table|nil
--- @return string|nil
local function funder_list(entries)
  local names = {}
  for _, entry in ipairs(entries or {}) do
    local name = funder_text(entry)
    if name ~= '' then
      names[#names + 1] = name
    end
  end
  return #names > 0 and table.concat(names, ', ') or nil
end

--- Answer the funding blocks, without a heading: one paragraph for each
--- statement, then one list item for each award (source, id, recipients).
--- @param meta table Document metadata
--- @param ctx KitContext
--- @return pandoc.Blocks|nil Nil when there is no statement and no award
function M.funding(meta, ctx)
  local blocks = pandoc.Blocks({})
  local items = {}
  for _, group in ipairs(meta.funding or {}) do
    if text_of(group.statement) then
      blocks:insert(pandoc.Para(to_inlines(group.statement)))
    end
    for _, award in ipairs(group.awards or {}) do
      local parts = {}
      local source, recipients = funder_list(award.source), funder_list(award.recipient)
      if source ~= nil then
        parts[#parts + 1] = source
      end
      if text_of(award.id) then
        parts[#parts + 1] = '(' .. text_of(award.id) .. ')'
      end
      local line = table.concat(parts, ' ')
      if recipients ~= nil then
        local recipient = ctx.label('kit-funding-recipient'):gsub('{names}', function() return recipients end)
        line = line == '' and recipient or line .. ', ' .. recipient
      end
      if line ~= '' then
        items[#items + 1] = { pandoc.Plain(pandoc.Inlines(line)) }
      end
    end
  end
  if #items > 0 then
    blocks:insert(pandoc.BulletList(items))
  end
  return #blocks > 0 and blocks or nil
end

--- Answer a metadata value as plain Lua data for CSL JSON.
--- @param value any
--- @return any
local function plain(value)
  local kind = pandoc.utils.type(value)
  if kind == 'boolean' or kind == 'string' or kind == 'number' then
    return value
  elseif kind == 'List' then
    local items = {}
    for _, item in ipairs(value) do
      items[#items + 1] = plain(item)
    end
    return items
  elseif kind == 'table' then
    local map = {}
    for key, item in pairs(value) do
      map[key] = plain(item)
    end
    return map
  end
  return pandoc.utils.stringify(value)
end

--- Answer one CSL name: the given and family name of a name map, or a name
--- written as text, split at its first space as Quarto does.
--- @param value any
--- @return table|nil
local function csl_name(value)
  if pandoc.utils.type(value) == 'table' and value.name ~= nil then
    value = value.name
  end
  if pandoc.utils.type(value) == 'table' then
    if value.family ~= nil or value.given ~= nil then
      return {
        family = value.family and pandoc.utils.stringify(value.family) or nil,
        given = value.given and pandoc.utils.stringify(value.given) or nil,
      }
    end
    if value.literal ~= nil then
      return { literal = pandoc.utils.stringify(value.literal) }
    end
    return nil
  end
  local name = pandoc.utils.stringify(value)
  local given, family = name:match('^(%S+)%s+(.+)$')
  if given == nil then
    return name ~= '' and { family = name } or nil
  end
  return { given = given, family = family }
end

--- Answer the CSL names of a name value: one name or a list.
--- @param value any
--- @return table[]|nil
local function csl_names(value)
  local kind = pandoc.utils.type(value)
  local is_list = kind == 'List' or (type(value) == 'table' and kind ~= 'Inlines' and value[1] ~= nil)
  local list = is_list and value or { value }
  local names = {}
  for _, item in ipairs(list) do
    local name = csl_name(item)
    if name ~= nil then
      names[#names + 1] = name
    end
  end
  return #names > 0 and names or nil
end

--- Answer the year, the month and the day of an ISO date: `YYYY`, `YYYY-MM`
--- or `YYYY-MM-DD`, with or without a time.
--- @param value string
--- @return integer[] Parts, empty when the value is no ISO date
local function iso_parts(value)
  local date = value:gsub('[T ]%d%d:.*$', '')
  local year, rest = date:match('^(%d%d%d%d)(.*)$')
  local month, day = (rest or ''):match('^%-(%d%d?)%-(%d%d?)$')
  month = month or (rest or ''):match('^%-(%d%d?)$')
  local parts = { tonumber(year), tonumber(month), tonumber(day) }
  if year == nil or (rest ~= '' and month == nil) or (parts[2] or 1) > 12 or (parts[3] or 1) > 31 then
    return {}
  end
  return parts
end

--- Answer a CSL date from a map with `date-parts`, or from an ISO date. Any
--- other text warns and gives no date, because its numbers have no known order.
--- @param value any
--- @param key string Key of the date, for the message
--- @param ctx KitContext
--- @return table|nil
local function csl_date(value, key, ctx)
  local parts, written = {}, value
  if pandoc.utils.type(value) == 'table' and value['date-parts'] ~= nil then
    for _, part in ipairs(value['date-parts'][1] or {}) do
      parts[#parts + 1] = tonumber(pandoc.utils.stringify(part))
    end
    written = value.raw or value.literal
  else
    parts = iso_parts(text_of(value) or '')
  end
  if #parts > 0 then
    return { ['date-parts'] = { parts } }
  end
  if text_of(written) then
    ctx.warn(string.format('the date "%s" of the citation (%s) is not an ISO date, so the entry leaves it out; '
      .. 'use YYYY, YYYY-MM or YYYY-MM-DD.', text_of(written), key))
  end
  return nil
end

--- Answer the CSL item of the page: the keys of `citation`, with the title,
--- the authors, the date, the language, the DOI and the abstract of the page
--- where `citation` has none.
--- @param meta table Document metadata
--- @param ctx KitContext
--- @return table|nil Nil when `citation` is absent or false
function M.citation_item(meta, ctx)
  local citation = meta.citation
  if citation == nil or citation == false then
    return nil
  end
  if pandoc.utils.type(citation) ~= 'table' then
    citation = {}
  end
  local item = { id = ITEM_ID }
  for key, value in pairs(citation) do
    if NAME_KEYS[key] then
      item[key] = csl_names(value)
    elseif DATE_KEYS[key] then
      item[key] = csl_date(value, key, ctx)
    elseif not SKIP_KEYS[key] then
      item[UPPER_KEYS[key:lower()] or key] = plain(value)
    end
  end
  item.type = item.type or DEFAULT_TYPE
  if item.title == nil and meta.title ~= nil then
    item.title = pandoc.utils.stringify(meta.title)
  end
  if item.author == nil then
    item.author = csl_names(meta['by-author'] or {})
  end
  if citation.issued == nil and meta.date ~= nil then
    item.issued = csl_date(meta.date, 'date', ctx)
  end
  if item.language == nil and meta.lang ~= nil then
    item.language = pandoc.utils.stringify(meta.lang)
  end
  if item.DOI == nil and meta.doi ~= nil then
    item.DOI = pandoc.utils.stringify(meta.doi)
  end
  if item.abstract == nil and meta.abstract ~= nil then
    item.abstract = pandoc.utils.stringify(meta.abstract)
  end
  if item.page == nil and item['page-first'] ~= nil then
    item.page = item['page-first'] .. (item['page-last'] and ('-' .. item['page-last']) or '')
  end
  return item
end

--- Answer the "cite as" entry of the page, formatted by citeproc with the
--- page `csl` in the language of the page. A number or a label in the margin of the entry is left out.
--- @param meta table Document metadata
--- @param ctx KitContext
--- @return pandoc.Inlines|nil Nil when the page has no citation
function M.citation(meta, ctx)
  local item = M.citation_item(meta, ctx)
  if item == nil then
    return nil
  end
  local doc = pandoc.read(pandoc.json.encode({ item }), 'csljson')
  if meta.csl ~= nil then
    doc.meta.csl = meta.csl
  end
  doc.meta.lang = meta.lang
  local entry
  pandoc.utils.citeproc(doc).blocks:walk({
    Div = function(div)
      if entry == nil and div.classes:includes('csl-entry') then
        entry = div
      end
    end,
  })
  if entry == nil or entry.content[1] == nil then
    return nil
  end
  return pandoc.utils.blocks_to_inlines(entry.content):walk({
    Span = function(span)
      if span.classes:includes('csl-left-margin') then
        return {}
      elseif span.classes:includes('csl-right-inline') then
        return span.content
      end
    end,
  })
end

--- Answer one part of the end matter: a heading and its content, in a div.
--- @param name string `funding`, `credit` or `citation`
--- @param title string Heading text
--- @param content pandoc.Blocks
--- @param format string
--- @param level integer Heading level
--- @return pandoc.Div
local function part(name, title, content, format, level)
  local heading_classes = { 'unnumbered' }
  if format == 'revealjs' then
    heading_classes[#heading_classes + 1] = 'unlisted'
    heading_classes[#heading_classes + 1] = 'scrollable'
  end
  local blocks = pandoc.Blocks({
    pandoc.Header(level, pandoc.Inlines(title), pandoc.Attr('kit-' .. name, heading_classes)),
  })
  blocks:extend(content)
  local classes = { 'kit-end-matter', 'kit-' .. name }
  if format == 'html' then
    classes[#classes + 1] = 'appendix'
  end
  return pandoc.Div(blocks, pandoc.Attr('', classes))
end

--- Answer the Typst call of the CRediT table.
--- @param list KitAuthor[]
--- @param settings table End matter settings
--- @param ctx KitContext
--- @return pandoc.RawBlock|nil
local function credit_typst(list, settings, ctx)
  local framed = settings.framed == true
  local compact = settings.compact
  if compact == nil then
    compact = framed
  end
  local matrix = authors.credit_matrix(list, ctx, compact)
  if matrix == nil then
    return nil
  end
  return pandoc.RawBlock('typst', string.format('#kit-credit-table(%s, %s, %s, legend: %s, framed: %s)',
    escape.typst_string(ctx.label('kit-credit-title')), escape.typst_literal(matrix.head),
    escape.typst_literal(matrix.rows), escape.typst_literal(matrix.legend), framed and 'true' or 'false'))
end

--- Answer the Typst blocks of the citation: an update of `kit-citation-data`,
--- then a call of `kit-citation-section` unless the template makes it.
--- @param entry pandoc.Inlines
--- @param settings table End matter settings
--- @param ctx KitContext
--- @return pandoc.Blocks
local function citation_typst(entry, settings, ctx)
  local inlines = pandoc.Inlines({ pandoc.RawInline('typst', string.format(
    '#kit-citation-data.update((title: %s, label: %s, body: [',
    escape.typst_string(ctx.label('kit-citation-title')), escape.typst_string(ctx.label('kit-citation-cite-as')))) })
  inlines:extend(entry)
  inlines:insert(pandoc.RawInline('typst', ']))'))
  local blocks = pandoc.Blocks({ pandoc.Plain(inlines) })
  if not settings.citation_in_template then
    blocks:insert(pandoc.RawBlock('typst', '#kit-citation-section()'))
  end
  return blocks
end

--- Answer the end matter of a document: funding, then CRediT, then citation.
--- HTML gets the `appendix` class, which Quarto moves into its appendix, and
--- no citation part, since Quarto shows its own.
--- In a deck, each part is a slide with a level 2 heading.
--- @param meta table Document metadata
--- @param format 'html'|'typst'|'revealjs'
--- @param settings { funding: boolean|nil, credit: boolean|nil, citation: boolean|nil, level: integer|nil, authors: KitAuthor[]|nil, framed: boolean|nil, compact: boolean|nil, citation_in_template: boolean|nil }|nil Each part is on unless false; `level` is the heading level (1 in Typst, else 2); `authors` is the list of `authors.collect`, read from `meta` when absent. Typst only: `framed` puts the CRediT table in a tinted frame with a bold title, `compact` gives initials, marks and a legend (default: `framed`), and `citation_in_template` leaves the `kit-citation-section()` call to the template, after the bibliography.
--- @param ctx KitContext
--- @return pandoc.Blocks Empty when no part has content
function M.blocks(meta, format, settings, ctx)
  settings = settings or {}
  local level = settings.level or (format == 'typst' and 1 or 2)
  local blocks = pandoc.Blocks({})
  if settings.funding ~= false then
    local funding = M.funding(meta, ctx)
    if funding ~= nil then
      blocks:insert(part('funding', ctx.label('kit-funding-title'), funding, format, level))
    end
  end
  if settings.credit ~= false then
    local list = settings.authors or authors.collect(meta, ctx)
    if format == 'typst' then
      local call = credit_typst(list, settings, ctx)
      if call ~= nil then
        blocks:insert(call)
      end
    else
      local table_block = authors.credit_table(list, ctx)
      if table_block ~= nil then
        blocks:insert(part('credit', ctx.label('kit-credit-title'), pandoc.Blocks({ table_block }), format, level))
      end
    end
  end
  if settings.citation ~= false and format ~= 'html' then
    local entry = M.citation(meta, ctx)
    if entry ~= nil and format == 'typst' then
      blocks:extend(citation_typst(entry, settings, ctx))
    elseif entry ~= nil then
      blocks:insert(part('citation', ctx.label('kit-citation-title'), pandoc.Blocks({
        pandoc.Para(pandoc.Inlines(ctx.label('kit-citation-cite-as'))),
        pandoc.Div({ pandoc.Para(entry) }, pandoc.Attr('', { 'kit-citation-entry' })),
      }), format, level))
    end
  end
  return blocks
end

--- Put the end matter after the references: after the `#refs` div when the
--- document has one, else at the end.
--- @param blocks pandoc.Blocks Document blocks
--- @param matter pandoc.Blocks Result of `end_matter.blocks`
--- @return pandoc.Blocks
function M.place(blocks, matter)
  if #matter == 0 then
    return blocks
  end
  for index, block in ipairs(blocks) do
    if block.t == 'Div' and block.identifier == 'refs' then
      local result = pandoc.Blocks({})
      for position = 1, index do
        result:insert(blocks[position])
      end
      result:extend(matter)
      for position = index + 1, #blocks do
        result:insert(blocks[position])
      end
      return result
    end
  end
  local result = pandoc.Blocks(blocks)
  result:extend(matter)
  return result
end

return M
