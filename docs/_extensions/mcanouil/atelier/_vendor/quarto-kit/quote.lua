--- @module "quote"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Attribution of a block quote
--- @description Finds who a block quote cites: the content of a `<footer>`
--- that ends the quote, or a last paragraph that starts with a dash. The glue
--- writes the quote and its attribution for each format.

local loader = dofile((debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './') .. 'loader.lua')
local str = loader.vendor('string')

local M = {}

--- @type string[] Dashes that mark an attribution, longest first.
M.DASHES = { '---', '--', '\u{2014}', '\u{2013}' }

--- Answer whether a block is a raw HTML tag.
--- @param block pandoc.Block
--- @param tag string Tag, for example `<footer>`
--- @return boolean
local function is_html_tag(block, tag)
  return block.t == 'RawBlock' and block.format:match('^html') ~= nil and str.trim(block.text) == tag
end

--- Answer the content of the `<footer>` that ends a quote.
--- @param blocks pandoc.Blocks Content of the quote
--- @return pandoc.Inlines|nil attribution Nil when no footer follows quoted text
--- @return integer|nil last Position of the last block of the quoted text
local function footer(blocks)
  if #blocks < 3 or not is_html_tag(blocks[#blocks], '</footer>') then
    return nil
  end
  local open = #blocks - 1
  while open > 0 and not is_html_tag(blocks[open], '<footer>') do
    open = open - 1
  end
  if open < 2 then
    return nil
  end
  local attribution = pandoc.Inlines({})
  for index = open + 1, #blocks - 1 do
    local block = blocks[index]
    if block.t ~= 'Plain' and block.t ~= 'Para' then
      return nil
    end
    if #attribution > 0 then
      attribution:insert(pandoc.Space())
    end
    attribution:extend(block.content)
  end
  if #attribution == 0 then
    return nil
  end
  return attribution, open - 1
end

--- Answer the dash that starts a paragraph.
--- @param block pandoc.Block
--- @return string|nil Dash, or nil for another block
local function leading_dash(block)
  if block.t ~= 'Para' and block.t ~= 'Plain' then
    return nil
  end
  local first = block.content[1]
  if first == nil or first.t ~= 'Str' then
    return nil
  end
  for _, dash in ipairs(M.DASHES) do
    if first.text:sub(1, #dash) == dash then
      return dash
    end
  end
  return nil
end

--- Answer the attribution of a block quote, and the quoted text without it.
--- A last paragraph that starts with a dash is a line of dialogue when another
--- paragraph starts with a dash too, and a number when a digit touches the
--- dash. A last paragraph with only a dash stops the render.
--- @param blockquote pandoc.BlockQuote Block quote, which stays as it is
--- @param ctx KitContext
--- @return pandoc.Inlines|nil attribution Attribution without its dash, or nil when the quote has none
--- @return pandoc.Blocks|nil body Quoted text, when the quote has an attribution
function M.attribution(blockquote, ctx)
  local blocks = blockquote.content
  local attribution, last = footer(blocks)
  if attribution == nil then
    local dash = #blocks > 1 and leading_dash(blocks[#blocks])
    if not dash then
      return nil
    end
    last = #blocks - 1
    for index = 1, last do
      if leading_dash(blocks[index]) then
        return nil
      end
    end
    attribution = blocks[#blocks].content:clone()
    local rest = attribution[1].text:sub(#dash + 1)
    if rest:match('^%d') then
      return nil
    end
    attribution[1] = pandoc.Str(rest)
    while attribution[1] ~= nil
      and (attribution[1].t == 'Space' or attribution[1].t == 'SoftBreak' or attribution[1].text == '') do
      attribution:remove(1)
    end
    if #attribution == 0 then
      ctx.stop('a block quote has a closing paragraph that holds only a dash; '
        .. 'write the source after the dash, for example "-- Name, 2026".')
    end
  end
  local body = pandoc.Blocks({})
  for index = 1, last do
    body:insert(blocks[index])
  end
  return attribution, body
end

return M
