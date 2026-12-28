--- @module "workshop"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Workshop blocks, exercise numbers, answers and session data
--- @description Reads the blocks of a workshop page (`.objectives`,
--- `.prerequisites`, `.exercise`, `.checkpoint` and `.answer`), numbers the
--- exercises and their answers, resolves `@sol-` and `@ans-` citations of
--- answers, and writes the blocks for HTML, Reveal.js and Typst.
--- Each block has a visible text title, so none relies on colour alone.
--- An answer is a `<details>` disclosure in HTML and a block of a Veil group
--- in Reveal.js. Typst has no disclosure, so the answers mode places each
--- answer: `end` collects it at the end behind an "Answer: page n" link,
--- `inline` keeps it in place, and `hide` leaves it out.

local loader = dofile((debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './') .. 'loader.lua')
local escape = loader.common('escape')
local terminal = loader.common('terminal')
local str = loader.vendor('string')

local M = {}

--- @type string[] Block kinds, in the order that `block_kind` tries them.
M.KINDS = { 'answer', 'objectives', 'prerequisites', 'checkpoint', 'exercise' }

--- @type string[] Answers modes of a Typst handout, the default first.
M.MODES = { 'end', 'inline', 'hide' }

--- @type string Separator between the parts of a block title.
M.SEPARATOR = ' · '

--- @type string Attribute that `number_exercises` sets on exercises and answers.
local NUMBER = 'kit-number'

--- @type table<string, boolean> Attributes that the blocks read, so the output drops them.
local OWN_ATTRIBUTES = { title = true, duration = true, [NUMBER] = true }

--- @type table<string, table<string, boolean>> Attributes that only one kind reads: the `format` of an exercise and the `name` of an answer.
local KIND_ATTRIBUTES = { exercise = { format = true }, answer = { name = true } }

--- @class KitWorkshopHead
--- @field kind string Block kind.
--- @field title string Visible title.
--- @field time string|nil Duration text.

-- Quarto rewrites a project metadata string as a path relative to the page when a file or folder of that name exists, so `workshop` reaches pages under `workshop/` as `../../workshop`. Strip the leading `../` and `./` segments to get the value back.
-- Upstream: https://github.com/quarto-dev/quarto-cli/issues/12963
-- Remove when: the minimum Quarto version includes the fix.
--- @param value string Value as the filter reads it
--- @return string Value without the leading `../` and `./` segments
function M.strip_rewrite(value)
  local text, count = value, 1
  while count > 0 do
    text, count = text:gsub('^%.%.?/', '')
  end
  return text
end

--- Parse a duration into minutes.
--- Accepts `25 min`, `25min`, `1 h`, `1h`, `1 h 30 min`, `1h30min`, and a
--- bare number, which counts as minutes.
--- @param text string Duration text
--- @return integer|nil minutes Minutes, or nil when the text is no duration
--- @return string|nil text Trimmed text, when it is no duration, to show as it is
function M.parse_duration(text)
  local value = tostring(text):match('^%s*(.-)%s*$')
  local lower = value:lower()
  local minutes = lower:match('^(%d+)$') or lower:match('^(%d+)%s*min$')
  if minutes then
    return math.tointeger(tonumber(minutes))
  end
  local hours = lower:match('^(%d+)%s*h$')
  if hours then
    return math.tointeger(tonumber(hours) * 60)
  end
  local h, m = lower:match('^(%d+)%s*h%s*(%d+)%s*min$')
  if h then
    return math.tointeger(tonumber(h) * 60 + tonumber(m))
  end
  return nil, value
end

--- Format minutes with the duration labels. The spaces become no-break
--- spaces, so the duration stays on one line.
--- @param minutes integer Duration in minutes
--- @param ctx KitContext
--- @return string Text, for example `25 min`, `1 h` or `1 h 30 min`
function M.format_duration(minutes, ctx)
  local hours = minutes // 60
  local rest = minutes % 60
  local key = 'kit-duration-minutes'
  if hours > 0 and rest > 0 then
    key = 'kit-duration-hours-minutes'
  elseif hours > 0 then
    key = 'kit-duration-hours'
  end
  local text = ctx.label(key):gsub('{h}', tostring(hours)):gsub('{m}', tostring(rest)):gsub(' ', '\u{00A0}')
  return text
end

--- Answer a duration as text: formatted when it parses, as written otherwise.
--- The duration of a block that does not parse warns; a session duration
--- can be free text, such as "Half a day".
--- @param value string|nil Duration text
--- @param ctx KitContext
--- @param kind string|nil Kind of the block, nil for the session
--- @return string|nil
local function duration_text(value, ctx, kind)
  if value == nil or value == '' then
    return nil
  end
  local minutes, text = M.parse_duration(value)
  if minutes ~= nil then
    return M.format_duration(minutes, ctx)
  end
  if kind ~= nil then
    ctx.warn('the duration "' .. text .. '" of a .' .. kind .. ' block is no duration, so it shows as written; '
      .. 'write it as 25 min, 1 h, 1 h 30 min or a number of minutes.')
  end
  return text ~= '' and text or nil
end

--- Answer the kind of a workshop block from its classes.
--- @param classes string[] Classes of a div
--- @return 'answer'|'objectives'|'prerequisites'|'checkpoint'|'exercise'|nil Kind, or nil for another div
function M.block_kind(classes)
  local set = {}
  for _, class in ipairs(classes) do
    set[class] = true
  end
  for _, kind in ipairs(M.KINDS) do
    if set[kind] then
      return kind
    end
  end
  return nil
end

--- Answer the text of an attribute, or nil when it is unset or empty.
--- @param div pandoc.Div|pandoc.CodeBlock
--- @param key string
--- @return string|nil
local function attribute(div, key)
  local value = div.attributes[key]
  return value ~= nil and value ~= '' and value or nil
end

--- Join the parts of a title that are set.
--- @param parts (string|nil)[] Parts, in order; nil parts are skipped
--- @param count integer Number of parts
--- @return string
local function join(parts, count)
  local kept = {}
  for index = 1, count do
    if parts[index] ~= nil then
      kept[#kept + 1] = parts[index]
    end
  end
  return table.concat(kept, M.SEPARATOR)
end

--- Read the head of a block: its title and its duration.
--- An exercise title is "Exercise", its number, its `title` and its `format`
--- attributes: "Exercise 2.1 · Add a page · pairs". An answer title is
--- "Answer", the number of its exercise, and its `title` or `name`.
--- Another block takes its `title` attribute, else its label.
--- @param div pandoc.Div Block
--- @param kind string Kind of `block_kind`
--- @param ctx KitContext
--- @return KitWorkshopHead
function M.head(div, kind, ctx)
  local number = attribute(div, NUMBER)
  local title
  if kind == 'exercise' then
    local label = ctx.label('kit-ws-exercise') .. (number and (' ' .. number) or '')
    title = join({ label, attribute(div, 'title'), attribute(div, 'format') }, 3)
  elseif kind == 'answer' then
    local label = ctx.label('kit-ws-answer')
    local own = attribute(div, 'title') or attribute(div, 'name')
    if own == label then
      own = nil
    end
    title = join({ label .. (number and (' ' .. number) or ''), own }, 2)
  else
    title = attribute(div, 'title') or ctx.label('kit-ws-' .. kind)
  end
  return { kind = kind, title = title, time = duration_text(attribute(div, 'duration'), ctx, kind) }
end

--- Read an objectives block. The objectives are the items of its first
--- bullet list; a block with no bullet list warns.
--- @param block pandoc.Div `.objectives` div
--- @param ctx KitContext
--- @return { title: string, time: string|nil, blocks: pandoc.Blocks, list: integer|nil }
--- `list` is the position of the objectives list in `blocks`.
function M.objectives(block, ctx)
  local head = M.head(block, 'objectives', ctx)
  local list = nil
  for position, content in ipairs(block.content) do
    if content.t == 'BulletList' then
      list = position
      break
    end
  end
  if list == nil then
    ctx.warn('the .objectives block "' .. head.title .. '" has no bullet list, so it lists no objectives; '
      .. 'write each objective as an item of a bullet list.')
  end
  return { title = head.title, time = head.time, blocks = block.content, list = list }
end

--- Number the exercises in document order, and give each answer the number
--- of the exercise that holds it, else of the last exercise before it.
--- The number is `<session>.<n>` when a session number is set, else `<n>`.
--- When an exercise has more than one answer, each of its answers adds its
--- position: `1.1`, `1.2`. It is the `kit-number` attribute, which `head` reads.
--- @param blocks pandoc.Blocks
--- @param settings { session: string|nil }|nil
--- @return pandoc.Blocks
function M.number_exercises(blocks, settings)
  local session = settings and settings.session or nil
  local count = 0
  local current = nil
  local answers = {}
  local function visit(list)
    for _, block in ipairs(list) do
      if block.t == 'Div' then
        local kind = M.block_kind(block.classes)
        if kind == 'exercise' then
          count = count + 1
          current = session and (session .. '.' .. count) or tostring(count)
          block.attributes[NUMBER] = current
          answers[count] = {}
        elseif kind == 'answer' and current ~= nil then
          block.attributes[NUMBER] = current
          table.insert(answers[count], block)
        end
        visit(block.content)
      elseif block.t == 'BlockQuote' or block.t == 'Figure' then
        visit(block.content)
      elseif block.t == 'BulletList' or block.t == 'OrderedList' then
        for _, item in ipairs(block.content) do
          visit(item)
        end
      elseif block.t == 'DefinitionList' then
        for _, item in ipairs(block.content) do
          for _, definition in ipairs(item[2]) do
            visit(definition)
          end
        end
      elseif block.t == 'Table' then
        local rows = {}
        for _, row in ipairs(block.head.rows) do
          rows[#rows + 1] = row
        end
        for _, body in ipairs(block.bodies) do
          for _, row in ipairs(body.head) do
            rows[#rows + 1] = row
          end
          for _, row in ipairs(body.body) do
            rows[#rows + 1] = row
          end
        end
        for _, row in ipairs(block.foot.rows) do
          rows[#rows + 1] = row
        end
        for _, row in ipairs(rows) do
          for _, cell in ipairs(row.cells) do
            visit(cell.contents)
          end
        end
      end
    end
  end
  visit(blocks)
  for _, list in ipairs(answers) do
    if #list > 1 then
      for position, answer in ipairs(list) do
        answer.attributes[NUMBER] = answer.attributes[NUMBER] .. '.' .. position
      end
    end
  end
  return blocks
end

--- Answer how a format shows the answers. HTML and Reveal.js keep each answer
--- in place, behind a disclosure or a Veil group. A Typst handout follows the
--- `answers` setting, `end` by default; an unknown value stops the render.
--- @param settings { answers: string|nil }
--- @param format 'html'|'revealjs'|'typst'
--- @param ctx KitContext
--- @return 'end'|'inline'|'hide'
function M.answers_mode(settings, format, ctx)
  if format ~= 'typst' then
    return 'inline'
  end
  local value = settings.answers
  if value == nil or value == '' then
    return M.MODES[1]
  end
  local text = M.strip_rewrite(tostring(value))
  for _, mode in ipairs(M.MODES) do
    if text == mode then
      return mode
    end
  end
  ctx.stop(string.format('unknown answers mode "%s"; use %s.', text, table.concat(M.MODES, ', ')))
end

--- Collect the answers that have an identifier, with their number.
--- @param blocks pandoc.Blocks
--- @return table<string, string|false> Number by identifier; false for an answer with no number
local function answer_index(blocks)
  local index = {}
  blocks:walk({
    Div = function(div)
      if div.identifier ~= '' and M.block_kind(div.classes) == 'answer' then
        index[div.identifier] = div.attributes[NUMBER] or false
      end
    end,
  })
  return index
end

--- Replace each citation of answers, such as `@sol-a` or `[@ans-b; @ans-a]`,
--- with links to the answers, labelled "Answer 2.1". A list joins its links
--- with a comma. With `mode = 'hide'`, the label stays and the link goes,
--- because the answer is not in the output. A citation that mixes answers
--- with other identifiers stays as it is, with a warning.
--- Run it after `number_exercises` and before the writer.
--- @param blocks pandoc.Blocks
--- @param settings { mode: string|nil }
--- @param ctx KitContext
--- @return pandoc.Blocks
function M.resolve_answer_refs(blocks, settings, ctx)
  local index = answer_index(blocks)
  if next(index) == nil then
    return blocks
  end
  local label = ctx.label('kit-ws-answer')
  return blocks:walk({
    Cite = function(cite)
      local found = 0
      for _, citation in ipairs(cite.citations) do
        if index[citation.id] ~= nil then
          found = found + 1
        end
      end
      if found == 0 then
        return nil
      end
      if found < #cite.citations then
        local ids = {}
        for _, citation in ipairs(cite.citations) do
          ids[#ids + 1] = '@' .. citation.id
        end
        ctx.warn('the citation [' .. table.concat(ids, '; ') .. '] mixes answers with other references, '
          .. 'so it is left as it is; cite the answers in a citation of their own.')
        return nil
      end
      local inlines = pandoc.Inlines({})
      for position, citation in ipairs(cite.citations) do
        if position > 1 then
          inlines:extend({ pandoc.Str(','), pandoc.Space() })
        end
        if #citation.prefix > 0 then
          inlines:extend(citation.prefix)
          inlines:insert(pandoc.Space())
        end
        local number = index[citation.id]
        local text = pandoc.Inlines(label .. (number and (' ' .. number) or ''))
        if settings.mode == 'hide' then
          inlines:extend(text)
        else
          inlines:insert(pandoc.Link(text, '#' .. citation.id, '', pandoc.Attr('', { 'quarto-xref' })))
        end
        inlines:extend(citation.suffix)
      end
      return inlines
    end,
  })
end

--- Read the session of a workshop: its number, its total and its duration.
--- @param settings { session: { number: string|nil, total: string|nil }|nil, duration: string|nil }
--- @param ctx KitContext
--- @return { number: string|nil, total: string|nil, text: string|nil, duration: string|nil }
--- `text` is "Session 2 of 7", or "Session 2" with no total; `duration` is
--- formatted when it parses, and kept as written otherwise.
function M.session(settings, ctx)
  local session = type(settings.session) == 'table' and settings.session or {}
  local number = session.number ~= nil and tostring(session.number) or nil
  local total = session.total ~= nil and tostring(session.total) or nil
  number = number ~= '' and number or nil
  total = total ~= '' and total or nil
  local text = nil
  if number ~= nil and total ~= nil then
    text = ctx.label('kit-ws-session-of'):gsub('{number}', number):gsub('{total}', total)
  elseif number ~= nil then
    text = ctx.label('kit-ws-session') .. ' ' .. number
  end
  local duration = settings.duration ~= nil and duration_text(tostring(settings.duration), ctx) or nil
  return { number = number, total = total, text = text, duration = duration }
end

--- Turn a Quarto solution into an answer. Quarto reads a `.solution` div, and
--- any div with a `sol-` identifier, as a `Proof` node. The answer keeps the
--- identifier, the classes, the attributes and the content, gets the
--- `answer` class, and the name of the proof as its `name` attribute.
--- With `settings.all` false, only a proof whose div has the `answer` class
--- changes, so a `.solution` stays Quarto's.
--- @param proof table Quarto `Proof` node
--- @param settings { all: boolean|nil }|nil
--- @return pandoc.Div|nil Answer, or nil to keep the node
function M.from_proof(proof, settings)
  if pandoc.utils.stringify(proof.type or ''):lower() ~= 'solution' then
    return nil
  end
  local div = proof.div
  if pandoc.utils.type(div) ~= 'Block' or div.t ~= 'Div' then
    return nil
  end
  local all = settings ~= nil and settings.all == true
  if not all and not div.classes:includes('answer') then
    return nil
  end
  local attr = div.attr:clone()
  attr.identifier = proof.identifier or ''
  attr.classes = attr.classes:filter(function(class)
    return class ~= 'solution' and class ~= 'answer'
  end)
  attr.classes:insert(1, 'answer')
  local name = proof.name ~= nil and pandoc.utils.stringify(proof.name) or ''
  if name ~= '' and attr.attributes.title == nil then
    attr.attributes.name = name
  end
  return pandoc.Div(div.content, attr)
end

--- Answer the title that an answer takes from its content: a heading that
--- starts it, unless the answer has a `title` or a `name`.
--- @param div pandoc.Div Answer
--- @return pandoc.Inlines|nil
function M.answer_title(div)
  local first = div.content[1]
  if first == nil or first.t ~= 'Header' or attribute(div, 'title') or attribute(div, 'name') then
    return nil
  end
  return first.content
end

--- Write a `.terminal` code block for a format. The block gets the
--- `kit-terminal` label as the title of its code window, unless it has a
--- `code-window-auto-label` of its own.
--- @param block pandoc.CodeBlock
--- @param format 'html'|'revealjs'|'typst'
--- @param index integer Position among the terminals of the document
--- @param ctx KitContext
--- @param write_typst (fun(lines: KitTerminalLine[], settings: { block: pandoc.CodeBlock }): pandoc.Blocks)|nil Typst writer in place of `terminal.typst`
--- @return pandoc.Blocks|nil blocks Nil when the block is no terminal
--- @return string|nil css Style of the prompts for the page head, empty in Typst
--- @return KitTerminalLine[]|nil lines
function M.terminal_block(block, format, index, ctx, write_typst)
  local lines = terminal.parse(block, ctx)
  if lines == nil then
    return nil
  end
  if attribute(block, 'code-window-auto-label') == nil then
    block.attributes['code-window-auto-label'] = ctx.label('kit-terminal')
  end
  if format == 'typst' then
    return (write_typst or terminal.typst)(lines, { block = block }), '', lines
  end
  local result = terminal[format](lines, { block = block, index = index })
  return pandoc.Blocks({ result.block }), result.css, lines
end

--- Declare a Veil group, hidden, unless the document declares it.
--- Veil reads `extensions.veil.groups`.
--- @param meta table Document metadata
--- @param name string Group name
--- @param label string Group label
function M.veil_group(meta, name, label)
  if type(meta.extensions) ~= 'table' then
    meta.extensions = pandoc.MetaMap({})
  end
  local veil = meta.extensions.veil
  if type(veil) ~= 'table' then
    veil = pandoc.MetaMap({})
    meta.extensions.veil = veil
  end
  local groups = veil.groups or pandoc.MetaList({})
  for _, group in ipairs(groups) do
    if group.name ~= nil and pandoc.utils.stringify(group.name) == name then
      return
    end
  end
  groups:insert(pandoc.MetaMap({
    name = pandoc.MetaString(name),
    shown = false,
    label = pandoc.MetaString(label),
  }))
  veil.groups = groups
end

--- Answer the author's classes and attributes of a block: every class but
--- the kind, and every attribute that the block does not read.
--- @param div pandoc.Div
--- @param kind string
--- @return string[] classes
--- @return table<integer, string[]> attributes
local function other_attr(div, kind)
  local classes = {}
  for _, class in ipairs(div.classes) do
    if class ~= kind then
      classes[#classes + 1] = class
    end
  end
  local attributes = {}
  for _, pair in ipairs(div.attributes) do
    if not OWN_ATTRIBUTES[pair[1]] and not (KIND_ATTRIBUTES[kind] or {})[pair[1]] then
      attributes[#attributes + 1] = { pair[1], pair[2] }
    end
  end
  return classes, attributes
end

--- Wrap the body of an HTML or Reveal.js block in a `kit-ws-body` div.
--- Pandoc turns a div that starts with a heading into the section of that
--- heading, and Reveal.js reads every section as a slide, so a body that
--- starts with a heading starts with an empty raw block.
--- @param blocks pandoc.Blocks
--- @return pandoc.Div
local function body_div(blocks)
  local body = pandoc.Blocks(blocks)
  if body[1] ~= nil and body[1].t == 'Header' then
    body:insert(1, pandoc.RawBlock('html', ''))
  end
  return pandoc.Div(body, pandoc.Attr('', { 'kit-ws-body' }))
end

--- Split an objective into its text and its further blocks.
--- @param item pandoc.Blocks List item
--- @return pandoc.Inlines text Inlines of a first paragraph, or the code of a first code block
--- @return integer rest Position of the first further block
local function objective_text(item)
  local first = item[1]
  if first ~= nil and (first.t == 'Plain' or first.t == 'Para') then
    return first.content, 2
  end
  if first ~= nil and first.t == 'CodeBlock' then
    return pandoc.Inlines({ pandoc.Code(first.text) }), 2
  end
  return pandoc.Inlines({}), 1
end

--- @class KitWorkshopSettings
--- @field look 'band'|'label'|nil Head of a block: a filled band, or a label line. Default `band`.
--- @field objectives 'checkboxes'|'list'|nil HTML objectives. Default `checkboxes`.
--- @field icons table<string, string>|nil Bootstrap Icons name by kind, for HTML and Reveal.js. Default: a square mark.
--- @field duration string|nil Session duration, which the first objectives block shows when it has none.
--- @field mode 'end'|'inline'|'hide'|nil Answers mode of `answers_mode`. Default `end`.
--- @field group string|nil Veil group of the answers in Reveal.js. Default `answers`.
--- @field dashed boolean|nil Dashed block edges in Typst.
--- @field theme string|nil Name of a Typst dictionary that changes the look of the Typst blocks, passed to `kit-ws-block` and `kit-ws-objectives` as `theme`. Default: none.

--- @class KitWorkshopWriter
--- @field blocks fun(blocks: pandoc.Blocks): pandoc.Blocks Writes the workshop blocks.
--- @field finish fun(): pandoc.Blocks Blocks to add at the end of the document.
--- @field group_used boolean True when a Reveal.js answer joined the default Veil group.

--- Make the writer of the workshop blocks of one format.
--- @param format 'html'|'revealjs'|'typst'
--- @param settings KitWorkshopSettings
--- @param ctx KitContext
--- @return KitWorkshopWriter
function M.writer(format, settings, ctx)
  local look = settings.look or 'band'
  local group = settings.group or 'answers'
  local mode = settings.mode or M.MODES[1]
  local theme = settings.theme
  if theme ~= nil and (type(theme) ~= 'string' or not theme:match('^[%a_][%w_-]*$')) then
    ctx.stop('the workshop theme "' .. tostring(theme) .. '" is no Typst identifier; name a dictionary of the template.')
  end
  local writer = { group_used = false }
  local heads = 0
  local objective_blocks = 0
  local answers = 0
  local collected = {}
  local hidden = {}

  local function head_html(kind, head, id)
    local icon = settings.icons and settings.icons[kind]
    local mark = icon and ('<i class="bi bi-' .. str.escape_html(icon) .. ' kit-ws-icon" aria-hidden="true"></i>')
      or '<span class="kit-ws-mark" aria-hidden="true"></span>'
    local inlines = pandoc.Inlines({
      pandoc.RawInline('html', '<p class="kit-ws-head" id="' .. id .. '">' .. mark .. '<span class="kit-ws-title">'),
    })
    inlines:extend(pandoc.Inlines(head.title))
    inlines:insert(pandoc.RawInline('html', '</span>'))
    if head.time ~= nil then
      inlines:insert(pandoc.RawInline('html', '<span class="kit-ws-time">' .. str.escape_html(head.time) .. '</span>'))
    end
    inlines:insert(pandoc.RawInline('html', '</p>'))
    return pandoc.Plain(inlines)
  end

  local function block_html(div, kind, head, body)
    heads = heads + 1
    local id = 'kit-ws-label-' .. heads
    local classes, attributes = other_attr(div, kind)
    table.insert(classes, 1, 'kit-ws-' .. look)
    table.insert(classes, 1, 'kit-ws-' .. kind)
    table.insert(classes, 1, 'kit-ws')
    attributes[#attributes + 1] = { 'role', 'group' }
    attributes[#attributes + 1] = { 'aria-labelledby', id }
    return pandoc.Div(
      { head_html(kind, head, id), body_div(body) },
      pandoc.Attr(div.identifier, classes, attributes)
    )
  end

  --- Equal text gives an equal id, so the copies of an objective share a tick.
  local function objective_id(inlines)
    return 'o-' .. pandoc.utils.sha1(pandoc.utils.stringify(inlines)):sub(1, 8)
  end

  local function objective_checkboxes(list)
    local blocks = pandoc.Blocks({})
    for _, item in ipairs(list.content) do
      local inlines, rest = objective_text(item)
      local aria = ''
      local id_text = inlines
      if #inlines == 0 then
        local name = pandoc.utils.stringify(pandoc.Blocks(item))
        aria = ' aria-label="' .. str.escape_html(name) .. '"'
        id_text = pandoc.Inlines(name)
      end
      local label = pandoc.Inlines({
        pandoc.RawInline('html', '<label class="kit-ws-objective"><input type="checkbox"' .. aria
          .. ' data-kit-objective="' .. objective_id(id_text) .. '"> '),
      })
      label:extend(inlines)
      label:insert(pandoc.RawInline('html', '</label>'))
      blocks:insert(pandoc.Plain(label))
      for position = rest, #item do
        blocks:insert(item[position])
      end
    end
    return blocks
  end

  local function objective_boxes(list)
    local items = {}
    for _, item in ipairs(list.content) do
      local inlines, rest = objective_text(item)
      local first = pandoc.Inlines({ pandoc.RawInline('html', '<span class="kit-ws-box" aria-hidden="true"></span>') })
      first:extend(inlines)
      local blocks = pandoc.Blocks({ pandoc.Plain(first) })
      for position = rest, #item do
        blocks:insert(item[position])
      end
      items[#items + 1] = blocks
    end
    return pandoc.Blocks({ pandoc.BulletList(items) })
  end

  local function typst_settings(head)
    local literal = escape.typst_literal({ time = head.time, look = look, dashed = settings.dashed == true })
    if theme == nil then
      return literal
    end
    return literal:sub(1, -2) .. ', theme: ' .. theme .. ')'
  end

  local function block_typst(kind, head, body, identifier)
    local blocks = pandoc.Blocks({
      pandoc.RawBlock('typst', '#kit-ws-block(' .. escape.typst_string(kind) .. ', '
        .. escape.typst_string(head.title) .. ', ['),
    })
    local last, before = body[#body], body[#body - 1]
    local linked = last ~= nil and last.t == 'RawBlock' and last.text:find('^#kit%-ws%-answer%-link') ~= nil
    -- The block before the link to an answer sticks to the link, so the link never sits alone on a page. A raw block
    -- can be half of a call that opens in an earlier block, so it is left as it is.
    local sticky = linked and before ~= nil and before.t ~= 'RawBlock'
    for position, content in ipairs(body) do
      if sticky and position == #body - 1 then
        blocks:insert(pandoc.RawBlock('typst', '#block(sticky: true)['))
        blocks:insert(content)
        blocks:insert(pandoc.RawBlock('typst', ']'))
      else
        blocks:insert(content)
      end
    end
    local label = identifier ~= '' and (' <' .. identifier .. '>') or ''
    blocks:insert(pandoc.RawBlock('typst', '], ' .. typst_settings(head) .. ')' .. label))
    return blocks
  end

  local function record_hidden(div)
    local function record(element)
      if element.identifier ~= nil and element.identifier ~= '' then
        hidden[element.identifier] = true
      end
    end
    record(div)
    div:walk({ Block = record, Inline = record })
  end

  local function answer(div, head)
    if format == 'html' then
      local id = div.identifier ~= '' and (' id="' .. str.escape_html(div.identifier) .. '"') or ''
      local disclosure = pandoc.Blocks({
        pandoc.RawBlock('html', '<details class="kit-ws kit-ws-answer kit-ws-' .. look .. '"' .. id .. '>'),
        pandoc.Plain({
          pandoc.RawInline('html', '<summary>'),
          pandoc.Span(pandoc.Inlines(head.title)),
          pandoc.RawInline('html', '</summary>'),
        }),
        body_div(div.content),
        pandoc.RawBlock('html', '</details>'),
      })
      local classes, attributes = other_attr(div, 'answer')
      if #classes == 0 and #attributes == 0 then
        return disclosure
      end
      return pandoc.Blocks({ pandoc.Div(disclosure, pandoc.Attr('', classes, attributes)) })
    end
    if format == 'revealjs' then
      local result = block_html(div, 'answer', head, div.content)
      if not result.classes:includes('veil') then
        result.classes:insert('veil')
        if result.attributes.group == nil then
          result.attributes.group = group
          writer.group_used = true
        end
      end
      return pandoc.Blocks({ result })
    end
    answers = answers + 1
    if mode == 'hide' then
      record_hidden(div)
      return pandoc.Blocks({})
    end
    if mode == 'inline' then
      return block_typst('answer', head, div.content, div.identifier)
    end
    local target = div.identifier ~= '' and div.identifier or ('kit-answer-' .. answers)
    collected[#collected + 1] = { title = head.title, target = target, content = div.content }
    return pandoc.Blocks({
      pandoc.RawBlock('typst', '#kit-ws-answer-link(<' .. target .. '>, label: '
        .. escape.typst_string(ctx.label('kit-ws-answer-page')) .. ')'),
    })
  end

  local function objectives(div)
    local read = M.objectives(div, ctx)
    objective_blocks = objective_blocks + 1
    local default_time = objective_blocks == 1 and settings.duration or nil
    local head = { kind = 'objectives', title = read.title, time = read.time or default_time }
    local body = pandoc.Blocks({})
    for position, content in ipairs(read.blocks) do
      if position ~= read.list then
        body:insert(content)
      elseif format == 'typst' then
        body:insert(pandoc.RawBlock('typst', '#kit-ws-objectives' .. (theme and ('(theme: ' .. theme .. ')') or '') .. '['))
        body:insert(content)
        body:insert(pandoc.RawBlock('typst', ']'))
      elseif format == 'revealjs' or settings.objectives == 'list' then
        body:extend(objective_boxes(content))
      else
        body:extend(objective_checkboxes(content))
      end
    end
    if format == 'typst' then
      return block_typst('objectives', head, body, div.identifier)
    end
    return pandoc.Blocks({ block_html(div, 'objectives', head, body) })
  end

  local function div_filter(div)
    local kind = M.block_kind(div.classes)
    if kind == nil then
      return nil
    end
    if kind == 'objectives' then
      return objectives(div)
    end
    local heading = kind == 'answer' and M.answer_title(div)
    if heading then
      div.attributes.title = pandoc.utils.stringify(heading)
      div.content:remove(1)
    end
    local head = M.head(div, kind, ctx)
    if kind == 'answer' then
      return answer(div, head)
    end
    if format == 'typst' then
      return block_typst(kind, head, div.content, div.identifier)
    end
    return pandoc.Blocks({ block_html(div, kind, head, div.content) })
  end

  function writer.blocks(blocks)
    blocks = blocks:walk({ Div = div_filter })
    if next(hidden) == nil then
      return blocks
    end
    return blocks:walk({
      Link = function(link)
        local identifier = link.target:match('^#(.+)$')
        if identifier == nil or not hidden[identifier] then
          return nil
        end
        ctx.warn('the link to "#' .. identifier .. '" is text only, because the answers mode "hide" leaves its answer out.')
        return link.content
      end,
    })
  end

  function writer.finish()
    local blocks = pandoc.Blocks({})
    if #collected == 0 then
      return blocks
    end
    blocks:insert(pandoc.RawBlock('typst', '#kit-ws-answers-heading(' .. escape.typst_string(ctx.label('kit-ws-answers')) .. ')'))
    for _, entry in ipairs(collected) do
      blocks:insert(pandoc.RawBlock('typst', '#heading(level: 2, numbering: none, '
        .. escape.typst_string(entry.title) .. ') <' .. entry.target .. '>'))
      blocks:extend(entry.content)
    end
    return blocks
  end

  return writer
end

return M
