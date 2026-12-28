--- Atelier - Workshop Filter
--- @module "atelier-workshop"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Publish the workshop mode and duration, and write the workshop and terminal blocks.
--- @description Reads the page model with `workshop/core.lua` in every
--- format, and gives it to the writer of the format: `workshop/html.lua` for
--- HTML, `workshop/revealjs.lua` for Reveal.js, and `workshop/typst.lua` for
--- Typst. The common `workshop.lua` writes the workshop blocks (objectives,
--- prerequisites, checkpoints, exercises and answers) in the Atelier look:
--- the Bootstrap icon of each kind in HTML and Reveal.js, and the
--- `atelier-ws-theme` of `typst/workshop-theme.typ` in Typst. The common
--- `terminal.lua` reads each `.terminal` code block; in HTML and Reveal.js
--- it writes the block and the style of its prompts, and this filter mutes
--- the output lines; in Typst the block goes into the code window of
--- `atelier-terminal`. In the other formats, the blocks stay as they are.
---
--- Options under `extensions.atelier`:
--- - `answers`: `end` (default), `inline` or `hide`, where a Typst handout places the answers.

local kit = require(quarto.utils.resolve_path('kit.lua'):gsub('%.lua$', ''))
local ctx = kit.ctx
local workshop = kit.loader.common('workshop')
local terminal = kit.loader.common('terminal')
local escape = kit.loader.common('escape')
local core = require(quarto.utils.resolve_path('workshop/core.lua'):gsub('%.lua$', ''))
local html = require(quarto.utils.resolve_path('workshop/html.lua'):gsub('%.lua$', ''))
local typst = require(quarto.utils.resolve_path('workshop/typst.lua'):gsub('%.lua$', ''))
local revealjs = require(quarto.utils.resolve_path('workshop/revealjs.lua'):gsub('%.lua$', ''))

--- @type string Name of the Typst theme of the workshop blocks.
local TYPST_THEME = 'atelier-ws-theme'

--- @type table<string, table> Writer of the page data of each format.
local WRITERS = { html = html, revealjs = revealjs, typst = typst }

--- @type table|nil The page model that the later passes read.
local model = nil

--- @type 'html'|'revealjs'|'typst'|nil The output format, set by the Meta pass.
local format = nil

--- @type integer Number of terminal blocks so far.
local terminals = 0

--- @type string[] Style of the terminal blocks, written once in the head.
local terminal_css = {}

--- Read the page model, then let the writer of the format publish the page.
--- @param meta table The document metadata
--- @return table|nil The changed metadata, or nil
local function publish(meta)
  model = core.page(meta)
  format = kit.output_format()
  if format == nil then
    return nil
  end
  return WRITERS[format].publish(meta, model)
end

--- Turn a Quarto solution of an `.answer` div, which Quarto makes of a div
--- with a `sol-` identifier, back into an answer.
--- @param proof table Quarto `Proof` node
--- @return pandoc.Div|nil
local function proof_filter(proof)
  return workshop.from_proof(proof, { all = false })
end

--- Answer the style of the output lines of a terminal block: the muted ink
--- on the line, and in the deck on its tokens too, as each format had it.
--- Pandoc gives each line of a highlighted block the id `<block id>-<n>`.
--- @param identifier string Identifier of the code block
--- @param lines KitTerminalLine[]
--- @param tokens boolean True to mute the tokens of the line too
--- @return string CSS, empty when no line is output
local function output_css(identifier, lines, tokens)
  local selectors = {}
  local prefix = '#' .. terminal.css_identifier(identifier) .. '-'
  for number, line in ipairs(lines) do
    if line.kind == 'output' then
      local id = prefix .. number
      selectors[#selectors + 1] = id
      if tokens then
        selectors[#selectors + 1] = id .. ' span'
      end
    end
  end
  if #selectors == 0 then
    return ''
  end
  return table.concat(selectors, ',\n') .. ' { color: var(--atelier-terminal-muted); }'
end

--- Answer a terminal block for Typst: the block without its prompts, in the
--- code window of `atelier-terminal`, which draws the prompt before each
--- prompt line and mutes the output lines. The call shadows `Skylighting` for
--- the block only, because Quarto gives its highlighter no line number.
--- @param block pandoc.CodeBlock
--- @param lines KitTerminalLine[]
--- @return pandoc.Blocks
local function typst_terminal(lines, settings)
  local block = settings.block
  local prompts, continuations = {}, {}
  for number, line in ipairs(lines) do
    if line.prompt ~= nil then
      prompts[#prompts + 1] = number
    elseif line.kind == 'command' then
      continuations[#continuations + 1] = number
    end
  end
  block.text = terminal.text(lines)
  return pandoc.Blocks({
    pandoc.RawBlock('typst', '#{ let Skylighting = atelier-terminal-skylighting(Skylighting); atelier-terminal('
      .. escape.typst_literal(prompts) .. ', ' .. escape.typst_literal(continuations) .. ')['),
    block,
    pandoc.RawBlock('typst', ']}'),
  })
end

--- Write a `.terminal` code block for the format. The block gets the
--- `kit-terminal` label as its code window title, unless it has a
--- `filename` or its own `code-window-auto-label`.
--- @param block pandoc.CodeBlock
--- @return pandoc.Block|pandoc.Blocks|nil
local function code_block(block)
  if format == nil then
    return nil
  end
  local blocks, css, lines = workshop.terminal_block(block, format, terminals + 1, ctx, typst_terminal)
  if blocks == nil then
    return nil
  end
  terminals = terminals + 1
  if format ~= 'typst' then
    for _, rule in ipairs({ css, output_css(block.identifier, lines, format == 'revealjs') }) do
      if rule ~= '' then
        terminal_css[#terminal_css + 1] = rule
      end
    end
  end
  return blocks
end

--- Prepare a workshop block: an answer that starts with a heading takes it
--- as its `title`, when it has no `title` or `name`, and in Typst the
--- level-1 headings of the block are nested, because each Typst block is a
--- content block of its parent.
--- @param div pandoc.Div
--- @return pandoc.Div|nil
local function prepare_block(div)
  local kind = workshop.block_kind(div.classes)
  if kind == nil then
    return nil
  end
  local heading = kind == 'answer' and workshop.answer_title(div)
  if heading then
    div.attributes.title = pandoc.utils.stringify(heading)
    div.content:remove(1)
  end
  if format == 'typst' then
    div.content = typst.mark_nested(div.content)
  end
  return div
end

--- Keep each workshop block of a layout in one cell. The core writes such a
--- block for Typst as a call that opens in one raw block and closes in a later
--- one, and Quarto makes a cell of each block of a layout.
--- @param div pandoc.Div
--- @return pandoc.Div|nil
local function keep_cells(div)
  if not (div.attributes['layout'] or div.attributes['layout-ncol'] or div.attributes['layout-nrow']) then
    return nil
  end
  for index, child in ipairs(div.content) do
    if child.t == 'Div' and workshop.block_kind(child.classes) then
      div.content[index] = pandoc.Div({ child })
    end
  end
  return div
end

--- Write the workshop blocks and the answers, and, in Typst, the end matter.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc|nil
local function document(doc)
  if format == nil then
    return nil
  end
  if #terminal_css > 0 then
    quarto.doc.include_text('in-header', '<style>\n' .. table.concat(terminal_css, '\n') .. '\n</style>')
  end
  local options = model.options
  local mode = workshop.answers_mode({ answers = options.answers and pandoc.utils.stringify(options.answers) }, format, ctx)
  local duration = model.duration and workshop.format_duration(model.duration, ctx)
  local writer = workshop.writer(format, {
    icons = format ~= 'typst' and core.ICONS or nil,
    theme = format == 'typst' and TYPST_THEME or nil,
    duration = duration,
    mode = mode,
  }, ctx)
  local blocks = workshop.number_exercises(doc.blocks:walk({ Div = prepare_block }))
  blocks = workshop.resolve_answer_refs(blocks, { mode = mode }, ctx)
  if format == 'typst' then
    blocks = blocks:walk({ Div = keep_cells })
  end
  doc.blocks = writer.blocks(blocks)
  local answers = writer.finish()
  if #answers > 0 then
    answers:insert(2, pandoc.RawBlock('typst', '#kit-chapter-end()'))
    doc.blocks:extend(answers)
  end
  if writer.group_used then
    workshop.veil_group(doc.meta, 'answers', ctx.label('kit-ws-answers'))
  end
  if format == 'typst' then
    doc = typst.finish(doc, model)
  end
  return doc
end

--- Filter tables run one after the other: pandoc finishes the `Meta` pass
--- before the other passes start, so the model is complete when they read
--- it. The `Proof` pass runs while the slot of a Quarto solution is still a
--- div, and the code blocks are written before the `Pandoc` pass.
return {
  { Meta = ctx.guard(publish) },
  { Proof = ctx.guard(proof_filter) },
  {
    CodeBlock = ctx.guard(code_block),
    Pandoc = ctx.guard(document),
  },
}
