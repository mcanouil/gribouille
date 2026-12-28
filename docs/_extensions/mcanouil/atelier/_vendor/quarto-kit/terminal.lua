--- @module "terminal"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Shell sessions in `.terminal` code blocks
--- @description Reads a `.terminal` code block into lines: a command after a
--- `$` prompt, a line that continues a command after a trailing `\`, or
--- output. Each writer keeps the text without the prompts, so a copy of the
--- code and a screen reader skip them, and draws the prompt as decoration:
--- a scoped style in HTML and Reveal.js, a PDF artefact in Typst.

local M = {}

--- @class KitTerminalLine
--- @field prompt string|nil Prompt of a command line, for example `$`; nil otherwise.
--- @field text string Text of the line, without the prompt.
--- @field kind 'command'|'output' A prompt line or a continued command, or output.

--- @type table<string, boolean> Answer of `highlighted` by class, filled on first use.
local highlights = {}

--- Answer whether a code block or inline code has a class that names a
--- language Pandoc can highlight. A block with no such class has no line
--- elements, so no writer can draw a prompt on it.
--- @param element pandoc.CodeBlock|pandoc.Code
--- @return boolean
function M.highlighted(element)
  for _, class in ipairs(element.classes) do
    if highlights[class] == nil then
      local html = pandoc.write(pandoc.Pandoc({ pandoc.CodeBlock('x', { class = class }) }), 'html')
      highlights[class] = html:find('<code%s+class="sourceCode%s+[^"]') ~= nil
    end
    if highlights[class] then
      return true
    end
  end
  return false
end

--- Read a `.terminal` code block into lines.
--- A line that starts with `$` and a space is a command, and loses those two
--- characters. A line that is only `$` is an empty command, and becomes one
--- space, because a highlighter drops an empty last line. A command that ends
--- with `\` goes on to the next line. Any other line is output, so an
--- indented `$` stays output, as in usage text.
--- @param code_block pandoc.CodeBlock Code block
--- @param ctx KitContext
--- @return KitTerminalLine[]|nil Lines, or nil when the block is no terminal or has no language class
function M.parse(code_block, ctx)
  if not code_block.classes:includes('terminal') then
    return nil
  end
  if not M.highlighted(code_block) then
    ctx.warn('the .terminal block "' .. (code_block.identifier ~= '' and code_block.identifier or code_block.text:sub(1, 30))
      .. '" has no language class, so it shows no prompt; add one, for example {.bash .terminal}.')
    return nil
  end
  local lines = {}
  local continued = false
  for line in (code_block.text .. '\n'):gmatch('(.-)\n') do
    local entry
    if continued then
      entry = { text = line, kind = 'command' }
    elseif line:match('^%$%s*$') then
      entry = { prompt = '$', text = ' ', kind = 'command' }
    elseif line:sub(1, 2) == '$ ' then
      entry = { prompt = '$', text = line:sub(3), kind = 'command' }
    else
      entry = { text = line, kind = 'output' }
    end
    continued = entry.kind == 'command' and entry.text:sub(-1) == '\\'
    lines[#lines + 1] = entry
  end
  return lines
end

--- Answer the text of the lines, without the prompts.
--- @param lines KitTerminalLine[]
--- @return string
function M.text(lines)
  local texts = {}
  for index, line in ipairs(lines) do
    texts[index] = line.text
  end
  return table.concat(texts, '\n')
end

--- Escape an identifier for a CSS `#id` selector, as `CSS.escape` does for
--- ASCII.
--- @param value string
--- @return string
function M.css_identifier(value)
  local escaped = value:gsub('[%z\1-\127]', function(char)
    if char:match('[%w_-]') then
      return char
    end
    return '\\' .. char
  end)
  return (escaped:gsub('^(%-?)(%d)', function(dash, digit)
    return dash .. '\\3' .. digit .. ' '
  end))
end

--- Answer the number of the first line of a code block, from `startFrom`.
--- @param code_block pandoc.CodeBlock
--- @return integer
local function first_number(code_block)
  return math.tointeger(tonumber(code_block.attributes.startFrom or '')) or 1
end

--- Answer the scoped style that draws the prompt before each command line.
--- Pandoc gives each line of a highlighted block the id `<block id>-<n>`, and
--- counts from `startFrom`.
--- The empty alternative text and `user-select` keep the prompt out of the
--- accessible text and out of a copy.
--- @param block pandoc.CodeBlock Code block, with an identifier
--- @param lines KitTerminalLine[]
--- @param numbered boolean|nil Draw the prompt after the line number, on its anchor
--- @return string CSS, empty when no line has a prompt
local function prompt_css(block, lines, numbered)
  local rules = {}
  local prefix = '#' .. M.css_identifier(block.identifier) .. '-'
  local first = first_number(block)
  local target = numbered and ' > a::after' or '::before'
  for index, line in ipairs(lines) do
    if line.prompt ~= nil then
      local content = '"' .. line.prompt:gsub('\\', '\\\\'):gsub('"', '\\"') .. ' "'
      rules[#rules + 1] = string.format(
        '%s%d%s { content: %s; content: %s / ""; }', prefix, first + index - 1, target, content, content)
    end
  end
  return table.concat(rules, '\n')
end

--- Write a terminal for HTML: the code block without the prompts, with the
--- `kit-terminal` and `kit-dark-surface` classes, and the scoped style of its prompts.
--- The glue adds the style to the page head. A block with no identifier gets
--- `kit-terminal-<index>`, so the style can name its lines.
--- @param lines KitTerminalLine[] Lines of `terminal.parse`
--- @param settings { block: pandoc.CodeBlock, index: integer, label: string|nil, numbered: boolean|nil }
--- `block` is the code block, `index` its position among the terminals of the
--- page, and `label` the title of its code window. `numbered` (the deck sets
--- it) draws the prompt after the line number.
--- @return { block: pandoc.CodeBlock, css: string }
function M.html(lines, settings)
  local block = settings.block
  if block.identifier == '' then
    block.identifier = 'kit-terminal-' .. settings.index
  end
  block.text = M.text(lines)
  block.classes:extend({ 'kit-terminal', 'kit-dark-surface' })
  if settings.label ~= nil and (block.attributes['code-window-auto-label'] or '') == '' then
    block.attributes['code-window-auto-label'] = settings.label
  end
  return { block = block, css = prompt_css(block, lines, settings.numbered) }
end

--- Write a terminal for Reveal.js. The deck draws the lines as HTML does, with
--- line numbers off unless the block sets `code-line-numbers`.
--- @param lines KitTerminalLine[] Lines of `terminal.parse`
--- @param settings { block: pandoc.CodeBlock, index: integer, label: string|nil } See `terminal.html`.
--- @return { block: pandoc.CodeBlock, css: string }
function M.revealjs(lines, settings)
  local block = settings.block
  if block.attributes['code-line-numbers'] == nil then
    block.attributes['code-line-numbers'] = 'false'
  end
  settings.numbered = block.attributes['code-line-numbers'] ~= 'false'
  return M.html(lines, settings)
end

--- Format a list of line numbers as a Typst array.
--- @param numbers integer[]
--- @return string
local function typst_array(numbers)
  if #numbers == 0 then
    return '()'
  end
  return '(' .. table.concat(numbers, ', ') .. (#numbers == 1 and ',' or '') .. ')'
end

--- Write a terminal for Typst: the code block without the prompts, inside a
--- call that shadows the `Skylighting` highlighter of the document with
--- `kit-terminal-skylighting` of `workshop.typ`, for this block
--- only. One division holds the whole call, so a filter that moves or wraps
--- the terminal never splits it.
--- @param lines KitTerminalLine[] Lines of `terminal.parse`
--- @param settings { block: pandoc.CodeBlock } `block` is the code block.
--- @return pandoc.Blocks
function M.typst(lines, settings)
  local block = settings.block
  block.text = M.text(lines)
  local prompts = {}
  for number, line in ipairs(lines) do
    if line.prompt ~= nil then
      prompts[#prompts + 1] = number
    end
  end
  return pandoc.Blocks({ pandoc.Div({
    pandoc.RawBlock('typst', '#{ let Skylighting = kit-terminal-skylighting(prompts: '
      .. typst_array(prompts) .. '); ['),
    block,
    pandoc.RawBlock('typst', '] }'),
  }) })
end

return M
