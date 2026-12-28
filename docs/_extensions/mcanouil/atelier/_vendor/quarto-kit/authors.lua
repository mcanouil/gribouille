--- @module "authors"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Authors of a document, for every format
--- @description Reads the authors that Quarto normalises (`by-author`), with
--- their affiliations, marks, CRediT roles and the native `photo` and
--- `photo-alt` keys, into one list. The list feeds the Typst title block and
--- closing page, the HTML title block, the deck and the CRediT table.

local loader = dofile((debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './') .. 'loader.lua')
local str = loader.vendor('string')
local data_uri = loader.common('data-uri')
local escape = loader.common('escape')
local text = loader.common('context').text

local M = {}

--- @class KitAffiliation
--- @field name string
--- @field department string|nil
--- @field address string|nil
--- @field city string|nil
--- @field region string|nil
--- @field postal_code string|nil
--- @field country string|nil
--- @field url string|nil
--- @field number integer Position of the affiliation in the document, from 1, the same for every author who shares it.

--- @class KitRole
--- @field term string CRediT term, for example `formal analysis`.
--- @field degree string|nil `lead`, `equal`, `supporting`, or nil when not given.

--- @class KitAuthor
--- @field name string
--- @field orcid string|nil
--- @field email string|nil
--- @field url string|nil
--- @field photo string|nil Data URI.
--- @field photo_path string|nil Photo file, for formats that embed the bytes.
--- @field photo_alt string|nil
--- @field degrees string|nil
--- @field note string|nil
--- @field affiliations KitAffiliation[]
--- @field marks { corresponding: boolean, equal: boolean, deceased: boolean }
--- @field roles KitRole[] CRediT roles.

--- @type string[] Marks of an author, in display order.
M.MARKS = { 'corresponding', 'equal', 'deceased' }

--- @type table<string, string> Quarto author attribute of each mark.
local MARK_ATTRIBUTES = { corresponding = 'corresponding', equal = 'equal-contributor', deceased = 'deceased' }

--- @type table<string, string> Visible sign of each mark, hidden from screen readers.
M.MARK_SIGNS = { corresponding = '\u{2709}\u{FE0E}', equal = '*', deceased = '\u{2020}' }

--- @type table<string, boolean> Degrees of contribution that have a label of their own.
local DEGREES = { lead = true, equal = true, supporting = true }

--- @type string Path data of the ORCID disc, in a 32 by 32 view box.
M.ORCID_DISC = 'M32 16c0 8.837-7.163 16-16 16-8.838 0-16-7.163-16-16C0 7.162 7.162 0 16 0c8.837 0 16 7.162 16 16Z'

--- @type string Path data of the ORCID glyph, in a 32 by 32 view box.
M.ORCID_GLYPH = 'M18.813 9.637h-5.45v13.9h5.474c4.555 0 7.35-3.378 7.35-6.95 0-1.635-.562-3.372-1.77-4.704-1.215-1.336-3.065-2.246-5.605-2.246ZM18.6 21.3h-2.813v-9.425H18.5c1.823 0 3.12.552 3.96 1.4.842.849 1.252 2.021 1.252 3.312 0 .784-.239 1.967-.993 2.948-.745.969-2.01 1.765-4.119 1.765ZM8.363 9.675v13.887h2.425V9.675H8.363ZM9.575 8.65c.84 0 1.513-.689 1.513-1.513 0-.823-.673-1.512-1.513-1.512-.838 0-1.512.674-1.512 1.513 0 .823.672 1.512 1.512 1.512Z'

--- @type table<string, boolean> Photo warnings already written in this render, by extension and author.
local warned = {}

--- Answer whether a metadata value is true.
--- @param value any
--- @return boolean
local function is_true(value)
  return value == true or text(value) == 'true'
end

--- Answer the display name of an author or a name map.
--- @param author table Author metadata, with `name`
--- @return string Name, empty when the author has none
function M.name_of(author)
  local name = author.name
  if name == nil then
    return ''
  end
  local kind = pandoc.utils.type(name)
  if kind == 'table' or kind == 'Meta' then
    if name.literal ~= nil then
      return text(name.literal) or ''
    end
    return ((text(name.given) or '') .. ' ' .. (text(name.family) or '')):gsub('^%s+', ''):gsub('%s+$', '')
  end
  return text(name) or ''
end

--- Answer the photo file of an author: a path that starts with `/` is from
--- the project root, any other path is from the document.
--- @param value string Value of the `photo` key
--- @return string Path to open
local function photo_file(value)
  if value:sub(1, 1) == '/' and quarto.project ~= nil and quarto.project.directory ~= nil then
    return pandoc.path.join({ quarto.project.directory, value:sub(2) })
  end
  return data_uri.from_document(value)
end

--- Read the photo of an author, or warn and answer nil when the file is not
--- an image or cannot be opened.
--- @param value string Value of the `photo` key
--- @param name string Author name, for the message
--- @param ctx KitContext
--- @return string|nil path
--- @return string|nil uri
local function read_photo(value, name, ctx)
  local path = photo_file(value)
  local ok, result = pcall(data_uri.encode, path, 'photo of the author ' .. name)
  if not ok then
    local key = ctx.name .. '\0' .. name .. '\0' .. value
    if not warned[key] then
      warned[key] = true
      ctx.warn(tostring(result):gsub('^[^\n]-%.lua:%d+: ', '') .. ' The author ' .. name .. ' shows no photo.')
    end
    return nil, nil
  end
  return path, result
end

--- Answer the affiliation entries of one author and number them in the
--- order of first use.
--- @param author table Author metadata
--- @param numbers table<string, integer> Number of each affiliation seen so far, by key
--- @return KitAffiliation[]
local function affiliations_of(author, numbers)
  local list = {}
  for _, affiliation in ipairs(author.affiliations or {}) do
    local name = text(affiliation.name)
    if name ~= nil then
      local entry = {
        name = name,
        department = text(affiliation.department),
        address = text(affiliation.address),
        city = text(affiliation.city),
        region = text(affiliation.region),
        postal_code = text(affiliation['postal-code']),
        country = text(affiliation.country),
        url = text(affiliation.url),
      }
      local key = text(affiliation.id) or table.concat({ name, entry.department or '', entry.city or '', entry.country or '' }, '\0')
      if numbers[key] == nil then
        numbers.count = numbers.count + 1
        numbers[key] = numbers.count
      end
      entry.number = numbers[key]
      list[#list + 1] = entry
    end
  end
  return list
end

--- Answer the CRediT roles of an author.
--- @param author table Author metadata
--- @return KitRole[]
local function roles_of(author)
  local roles = {}
  for _, entry in ipairs(author.roles or {}) do
    local term, degree
    if pandoc.utils.type(entry) == 'Inlines' or type(entry) == 'string' then
      term = text(entry)
    else
      term = text(entry['vocab-term'] or entry.role)
      degree = text(entry['degree-of-contribution'])
      degree = degree and degree:lower() or nil
    end
    if term ~= nil then
      roles[#roles + 1] = { term = term, degree = DEGREES[degree or ''] and degree or nil }
    end
  end
  return roles
end

--- Read the authors of a document, from Quarto's normalised `by-author`.
--- Each author keeps the native keys `photo` and `photo-alt`.
--- @param meta table Document metadata
--- @param ctx KitContext
--- @return KitAuthor[] Warns once per author and render with a photo and no `photo-alt`, however often it runs.
function M.collect(meta, ctx)
  local list = {}
  local numbers = { count = 0 }
  for _, author in ipairs(meta['by-author'] or {}) do
    local name = M.name_of(author)
    if name ~= '' then
      local extra = author.metadata or {}
      local attributes = author.attributes or {}
      local degrees = {}
      for _, degree in ipairs(author.degrees or {}) do
        degrees[#degrees + 1] = text(degree)
      end
      local note = author.note
      if pandoc.utils.type(note) == 'table' and note.text ~= nil then
        note = note.text
      end
      local entry = {
        name = name,
        orcid = text(author.orcid),
        email = text(author.email),
        url = text(author.url),
        degrees = #degrees > 0 and table.concat(degrees, ', ') or nil,
        note = text(note),
        affiliations = affiliations_of(author, numbers),
        marks = {},
        roles = roles_of(author),
      }
      for _, mark in ipairs(M.MARKS) do
        entry.marks[mark] = is_true(attributes[MARK_ATTRIBUTES[mark]])
      end
      local photo = text(extra.photo or author.photo)
      if photo ~= nil then
        entry.photo_path, entry.photo = read_photo(photo, name, ctx)
        if entry.photo ~= nil then
          entry.photo_alt = text(extra['photo-alt'] or author['photo-alt'])
          if entry.photo_alt == nil and not warned[ctx.name .. '\0' .. name] then
            warned[ctx.name .. '\0' .. name] = true
            ctx.warn(string.format(
              'the photo of the author %s has no alt text, so it is decorative. Add photo-alt to the author.', name))
          end
        end
      end
      list[#list + 1] = entry
    end
  end
  return list
end

--- Answer the email of the first corresponding author.
--- @param list KitAuthor[]
--- @return string|nil
function M.corresponding_email(list)
  for _, author in ipairs(list) do
    if author.marks.corresponding and author.email ~= nil then
      return author.email
    end
  end
  return nil
end

--- Format the bytes of a file as a Typst `bytes` call.
--- @param path string File
--- @return string Typst code
local function typst_bytes(path)
  local content = data_uri.read(path, 'photo')
  local parts = {}
  for index = 1, #content, 4096 do
    parts[#parts + 1] = table.concat({ content:byte(index, math.min(index + 4095, #content)) }, ',')
  end
  return 'bytes((' .. table.concat(parts, ',') .. ',))'
end

--- Format one Typst dictionary entry.
--- @param key string
--- @param code string Typst value
--- @return string
local function pair(key, code)
  return escape.typst_string(key) .. ': ' .. code
end

--- Format ordered key and value pairs as a Typst dictionary; a nil value is `none`.
--- @param entries { [1]: string, [2]: any }[]
--- @return string
local function dictionary(entries)
  local parts = {}
  for _, entry in ipairs(entries) do
    parts[#parts + 1] = pair(entry[1], escape.typst_literal(entry[2]))
  end
  return '(' .. table.concat(parts, ', ') .. ')'
end

--- Format the authors as a Typst array of dictionaries, for
--- `kit-author-grid`, `kit-author-legends` and the closing page. A mark is
--- its label when the author has it, and `none` otherwise; a photo is a
--- dictionary of `data` (bytes), `format` and `alt` (none when decorative).
--- @param list KitAuthor[]
--- @param ctx KitContext
--- @return string Typst array
function M.typst(list, ctx)
  local items = {}
  for _, author in ipairs(list) do
    local marks = {}
    for _, mark in ipairs(M.MARKS) do
      marks[#marks + 1] = pair(mark, author.marks[mark] and escape.typst_string(ctx.label('kit-author-' .. mark)) or 'none')
    end
    local affiliations = {}
    for _, affiliation in ipairs(author.affiliations) do
      affiliations[#affiliations + 1] = dictionary({
        { 'name', affiliation.name },
        { 'department', affiliation.department },
        { 'city', affiliation.city },
        { 'country', affiliation.country },
        { 'url', affiliation.url },
        { 'number', affiliation.number },
      })
    end
    local roles = {}
    for _, role in ipairs(author.roles) do
      roles[#roles + 1] = dictionary({ { 'term', role.term }, { 'degree', role.degree } })
    end
    local photo = 'none'
    if author.photo_path ~= nil then
      photo = '(' .. table.concat({
        pair('data', typst_bytes(author.photo_path)),
        pair('format', escape.typst_string(data_uri.kind(author.photo_path, 'photo').typst)),
        pair('alt', escape.typst_literal(author.photo_alt)),
      }, ', ') .. ')'
    end
    local function array(values)
      return '(' .. table.concat(values, ', ') .. (#values > 0 and ',' or '') .. ')'
    end
    items[#items + 1] = '(' .. table.concat({
      pair('name', escape.typst_string(author.name)),
      pair('orcid', escape.typst_literal(author.orcid)),
      pair('email', escape.typst_literal(author.email)),
      pair('url', escape.typst_literal(author.url)),
      pair('degrees', escape.typst_literal(author.degrees)),
      pair('note', escape.typst_literal(author.note)),
      pair('photo', photo),
      pair('affiliations', array(affiliations)),
      pair('marks', '(' .. table.concat(marks, ', ') .. ')'),
      pair('roles', array(roles)),
    }, ', ') .. ')'
  end
  return '(' .. table.concat(items, ', ') .. (#items > 0 and ',' or '') .. ')'
end

--- Answer the ORCID link of an author, named "ORCID profile for <name>".
--- @param author KitAuthor
--- @param ctx KitContext
--- @return string HTML
local function html_orcid(author, ctx)
  local label = ctx.label('kit-author-orcid-profile'):gsub('{name}', function() return author.name end)
  return '<a class="kit-orcid" href="https://orcid.org/' .. str.escape_attribute(author.orcid)
    .. '" aria-label="' .. str.escape_attribute(label) .. '">'
    .. '<svg viewBox="0 0 32 32" aria-hidden="true" focusable="false">'
    .. '<path class="kit-orcid-disc" d="' .. M.ORCID_DISC .. '"/>'
    .. '<path class="kit-orcid-glyph" fill-rule="evenodd" d="' .. M.ORCID_GLYPH .. '"/></svg></a>'
end

--- Answer a mark that screen readers read as its label.
--- @param mark string `corresponding`, `equal` or `deceased`
--- @param ctx KitContext
--- @return string HTML
local function html_mark(mark, ctx)
  return '<span class="kit-author-mark kit-author-' .. mark .. '"><span aria-hidden="true">' .. M.MARK_SIGNS[mark]
    .. '</span><span class="visually-hidden">' .. str.escape_html(ctx.label('kit-author-' .. mark)) .. '</span></span>'
end

--- Answer the markup of one author.
--- @param author KitAuthor
--- @param settings { photos: boolean, marks: boolean, grouped: boolean }
--- @param ctx KitContext
--- @return string HTML
local function html_author(author, settings, ctx)
  local name = str.escape_html(author.name)
  if author.url ~= nil then
    name = '<a href="' .. str.escape_attribute(author.url) .. '">' .. name .. '</a>'
  end
  local head = {}
  if settings.photos and author.photo ~= nil then
    head[#head + 1] = '<img class="kit-author-photo" src="' .. author.photo .. '" alt="'
      .. str.escape_attribute(author.photo_alt or '') .. '">'
  end
  head[#head + 1] = '<span class="kit-author-name">' .. name .. '</span>'
  if author.degrees ~= nil then
    head[#head + 1] = '<span class="kit-author-degrees">' .. str.escape_html(author.degrees) .. '</span>'
  end
  if not settings.grouped and #author.affiliations > 0 then
    local numbers = {}
    for _, affiliation in ipairs(author.affiliations) do
      numbers[#numbers + 1] = tostring(affiliation.number)
    end
    head[#head + 1] = '<sup class="kit-author-affiliations">' .. table.concat(numbers, ',') .. '</sup>'
  end
  if settings.marks then
    for _, mark in ipairs(M.MARKS) do
      if author.marks[mark] then
        head[#head + 1] = html_mark(mark, ctx)
      end
    end
  end
  if author.orcid ~= nil then
    head[#head + 1] = html_orcid(author, ctx)
  end
  if not settings.grouped then
    return '<span class="kit-author">' .. table.concat(head) .. '</span>'
  end
  local lines = { '<p class="kit-author-head">' .. table.concat(head, ' ') .. '</p>' }
  if author.email ~= nil then
    lines[#lines + 1] = '<p class="kit-author-email"><a href="mailto:' .. str.escape_attribute(author.email) .. '">'
      .. str.escape_html(author.email) .. '</a></p>'
  end
  for _, affiliation in ipairs(author.affiliations) do
    local label = str.escape_html(affiliation.name)
    if affiliation.url ~= nil then
      label = '<a href="' .. str.escape_attribute(affiliation.url) .. '">' .. label .. '</a>'
    end
    lines[#lines + 1] = '<p class="kit-author-affiliation">' .. label .. '</p>'
  end
  if author.note ~= nil then
    lines[#lines + 1] = '<p class="kit-author-note">' .. str.escape_html(author.note) .. '</p>'
  end
  return '<div class="kit-author" role="listitem">' .. table.concat(lines) .. '</div>'
end

--- Answer the legend lines of the marks that the authors use.
--- @param list KitAuthor[]
--- @param ctx KitContext
--- @return string[] Lines, as HTML list items
local function html_legends(list, ctx)
  local lines = {}
  local email = M.corresponding_email(list)
  for _, mark in ipairs(M.MARKS) do
    local used = false
    for _, author in ipairs(list) do
      used = used or author.marks[mark]
    end
    if used then
      local line = '<span aria-hidden="true">' .. M.MARK_SIGNS[mark] .. '</span> '
        .. str.escape_html(ctx.label('kit-author-' .. mark))
      if mark == 'corresponding' and email ~= nil then
        line = line .. ': <a href="mailto:' .. str.escape_attribute(email) .. '">' .. str.escape_html(email) .. '</a>'
      end
      lines[#lines + 1] = '<li>' .. line .. '</li>'
    end
  end
  return lines
end

--- @type string[] Fields of the one line description of an affiliation.
M.AFFILIATION_FIELDS = { 'name', 'department', 'city', 'country' }

--- @type string[] Fields of the description of an affiliation with its postal address.
M.ADDRESS_FIELDS = { 'name', 'department', 'address', 'city', 'region', 'postal_code', 'country' }

--- Answer the one line description of an affiliation: its fields that are
--- set, joined with commas.
--- @param affiliation KitAffiliation
--- @param fields string[]|nil `M.AFFILIATION_FIELDS` (default) or `M.ADDRESS_FIELDS`
--- @return string Line, for example `Lab, Department of Genomics, Lille, France`
function M.affiliation_line(affiliation, fields)
  local parts = {}
  for _, field in ipairs(fields or M.AFFILIATION_FIELDS) do
    parts[#parts + 1] = affiliation[field]
  end
  return table.concat(parts, ', ')
end

--- Answer the numbered affiliation lines of all authors, each once.
--- @param list KitAuthor[]
--- @param fields string[] Fields of each line
--- @return string[] Lines, as HTML list items
local function html_affiliations(list, fields)
  local lines = {}
  for _, author in ipairs(list) do
    for _, affiliation in ipairs(author.affiliations) do
      if lines[affiliation.number] == nil then
        lines[affiliation.number] = '<li><sup>' .. affiliation.number .. '</sup> '
          .. str.escape_html(M.affiliation_line(affiliation, fields)) .. '</li>'
      end
    end
  end
  return lines
end

--- Answer the author display of an HTML title block or title slide.
--- Grouped: one block for each author with photo, email, affiliations and
--- note. Not grouped: one line of names with affiliation numbers, then the
--- numbered affiliations. Both end with the legend of the marks used.
--- @param list KitAuthor[]
--- @param settings { photos: boolean, marks: boolean, grouped: boolean, address: boolean }|nil `photos`, `marks` and `grouped` default to true; `address` (default false) adds the postal address to each affiliation line.
--- @param ctx KitContext
--- @return string HTML, empty when the list is empty
function M.html(list, settings, ctx)
  if #list == 0 then
    return ''
  end
  settings = settings or {}
  local resolved = {
    photos = settings.photos ~= false,
    marks = settings.marks ~= false,
    grouped = settings.grouped ~= false,
  }
  local fields = settings.address and M.ADDRESS_FIELDS or M.AFFILIATION_FIELDS
  local people = {}
  for _, author in ipairs(list) do
    people[#people + 1] = html_author(author, resolved, ctx)
  end
  local blocks = {}
  if resolved.grouped then
    blocks[1] = '<div class="kit-authors" role="list">' .. table.concat(people) .. '</div>'
  else
    blocks[1] = '<p class="kit-authors">' .. table.concat(people, '<span class="kit-author-separator">, </span>') .. '</p>'
    local affiliations = html_affiliations(list, fields)
    if #affiliations > 0 then
      blocks[#blocks + 1] = '<ol class="kit-affiliations">' .. table.concat(affiliations) .. '</ol>'
    end
  end
  if resolved.marks then
    local legends = html_legends(list, ctx)
    if #legends > 0 then
      blocks[#blocks + 1] = '<ul class="kit-author-legends">' .. table.concat(legends) .. '</ul>'
    end
  end
  return table.concat(blocks, '\n')
end

--- @type table<string, string> Mark of each degree of contribution, in the compact CRediT table.
M.CREDIT_MARKS = { lead = 'L', equal = 'E', supporting = 'S' }

--- @type string Mark of a role with no degree of contribution, in the compact CRediT table.
M.CREDIT_CONTRIBUTED = '\u{2022}'

--- @type string[] Degrees of contribution, in legend order.
local CREDIT_DEGREES = { 'lead', 'equal', 'supporting', 'contributed' }

--- Answer the first letters of each word of a name: `AA` for `Ana Author`, or
--- `AnAu` with a length of 2.
--- @param name string
--- @param length integer Letters of each word
--- @return string
local function abbreviate(name, length)
  local parts = {}
  for word in name:gmatch('%S+') do
    parts[#parts + 1] = pandoc.text.upper(pandoc.text.sub(word, 1, 1)) .. pandoc.text.sub(word, 2, length)
  end
  return table.concat(parts)
end

--- Answer a short name for each author, each one different: the initials, with
--- more letters of each word when two authors share them, or with a number when
--- two authors have the same name.
--- @param list KitAuthor[]
--- @return string[]
local function short_names(list)
  local longest = 1
  for _, author in ipairs(list) do
    longest = math.max(longest, pandoc.text.len(author.name))
  end
  local result, repeats = {}, {}
  for length = 1, longest do
    local count = {}
    for _, author in ipairs(list) do
      local short = abbreviate(author.name, length)
      count[short] = (count[short] or 0) + 1
    end
    for index, author in ipairs(list) do
      local short = abbreviate(author.name, length)
      if result[index] == nil and count[short] == 1 then
        result[index] = short
      end
    end
  end
  for index, author in ipairs(list) do
    if result[index] == nil then
      local full = abbreviate(author.name, longest)
      repeats[full] = (repeats[full] or 0) + 1
      result[index] = abbreviate(author.name, 1) .. repeats[full]
    end
  end
  return result
end

--- Answer the CRediT matrix of the authors: the roles as rows, in order of
--- first use, and the authors as columns. Full: the columns are the names
--- and each cell holds the label of the degree (lead, equal, supporting,
--- else contributed). Compact: the columns are short names, each cell
--- holds a mark (L, E, S, or a bullet), and a legend line explains the marks used.
--- @param list KitAuthor[]
--- @param ctx KitContext
--- @param compact boolean|nil
--- @return { head: string[], rows: string[][], legend: string|nil }|nil Nil when no author has a role; `head` starts with the role label and each row with the role.
function M.credit_matrix(list, ctx, compact)
  local rows, by_term, used = {}, {}, {}
  for column, author in ipairs(list) do
    for _, role in ipairs(author.roles) do
      local row = by_term[role.term]
      if row == nil then
        row = { pandoc.text.upper(pandoc.text.sub(role.term, 1, 1)) .. pandoc.text.sub(role.term, 2) }
        for other = 1, #list do
          row[other + 1] = ''
        end
        by_term[role.term] = row
        rows[#rows + 1] = row
      end
      local degree = role.degree or 'contributed'
      used[degree] = true
      if compact then
        row[column + 1] = M.CREDIT_MARKS[degree] or M.CREDIT_CONTRIBUTED
      else
        row[column + 1] = ctx.label('kit-credit-' .. degree)
      end
    end
  end
  if #rows == 0 then
    return nil
  end
  local head = { ctx.label('kit-credit-role') }
  local short = compact and short_names(list)
  for index, author in ipairs(list) do
    head[#head + 1] = short and short[index] or author.name
  end
  local legend
  if compact then
    local entries = {}
    for _, degree in ipairs(CREDIT_DEGREES) do
      if used[degree] then
        entries[#entries + 1] = (M.CREDIT_MARKS[degree] or M.CREDIT_CONTRIBUTED) .. ' ' .. ctx.label('kit-credit-' .. degree)
      end
    end
    legend = table.concat(entries, ' \u{B7} ')
  end
  return { head = head, rows = rows, legend = legend }
end

--- Answer the CRediT table of the authors as a Pandoc table, from the full
--- matrix of `authors.credit_matrix`. The first cell of each row is a row header.
--- @param list KitAuthor[]
--- @param ctx KitContext
--- @return pandoc.Table|nil Nil when no author has a role
function M.credit_table(list, ctx)
  local matrix = M.credit_matrix(list, ctx, false)
  if matrix == nil then
    return nil
  end
  local function cell(content, scope)
    local attr = scope and pandoc.Attr('', {}, { scope = scope }) or pandoc.Attr()
    return pandoc.Cell(pandoc.Blocks({ pandoc.Plain(pandoc.Inlines(content)) }), pandoc.AlignDefault, 1, 1, attr)
  end
  local head, specs = {}, {}
  for index, content in ipairs(matrix.head) do
    head[index] = cell(content, 'col')
    specs[index] = { index == 1 and pandoc.AlignLeft or pandoc.AlignCenter, pandoc.ColWidthDefault }
  end
  local body = {}
  for _, row in ipairs(matrix.rows) do
    local cells = {}
    for index, content in ipairs(row) do
      cells[index] = cell(content, index == 1 and 'row' or nil)
    end
    body[#body + 1] = pandoc.Row(cells)
  end
  return pandoc.Table(
    { long = {}, short = {} },
    specs,
    pandoc.TableHead({ pandoc.Row(head) }),
    { { attr = pandoc.Attr(), body = body, head = {}, row_head_columns = 1 } },
    pandoc.TableFoot()
  )
end

return M
