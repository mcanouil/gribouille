--- @module "closing"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief The closing of a document: thanks, content, links, rights and contacts
--- @description One closing model feeds the HTML closing section, the Typst
--- closing section or closing page, and the closing slide of a deck. The
--- content comes from `text` or from a Markdown `file`, the rights from the
--- Quarto `copyright` and `license`, and the contacts from the authors.

local loader = dofile((debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './') .. 'loader.lua')
local authors = loader.common('authors')
local slots = loader.common('slots')
local data_uri = loader.common('data-uri')
local escape = loader.common('escape')

local M = {}

--- @class KitClosing
--- @field title pandoc.Inlines
--- @field content pandoc.Blocks|nil
--- @field links pandoc.Inlines[]
--- @field copyright pandoc.Inlines|nil
--- @field licence pandoc.Inlines|nil
--- @field rights pandoc.Inlines|nil Copyright and licence, one on each line.
--- @field contacts KitAuthor[] Authors with an email or an ORCID: name, email and ORCID only.

--- @type string[] Keys that the closing settings accept.
local KEYS = { 'title', 'text', 'file', 'links', 'rights', 'copyright', 'licence', 'contacts', 'shown', 'authors' }

--- Answer a value as inlines: inlines as they are, blocks as their inlines,
--- and text read as Markdown.
--- @param value any
--- @return pandoc.Inlines
local function to_inlines(value)
  local kind = pandoc.utils.type(value)
  if kind == 'Inlines' then
    return value
  elseif kind == 'Blocks' then
    return pandoc.utils.blocks_to_inlines(value)
  end
  return pandoc.utils.blocks_to_inlines(pandoc.read(tostring(value), 'markdown').blocks)
end

--- Read an on and off switch: `true` when it is not set.
--- @param settings table
--- @param key string
--- @param ctx KitContext
--- @return boolean
local function switch(settings, key, ctx)
  local value = settings[key]
  if value == nil then
    return true
  end
  if type(value) ~= 'boolean' then
    ctx.stop(string.format('closing: `%s` accepts only true or false, not "%s".', key, pandoc.utils.stringify(value)))
  end
  return value
end

--- Answer the content of the closing: the Markdown of `text`, or of the file
--- at `file`, relative to the document.
--- @param settings table
--- @param ctx KitContext
--- @return pandoc.Blocks|nil
local function content_of(settings, ctx)
  if settings.text ~= nil and settings.file ~= nil then
    ctx.stop('closing: `text` and `file` are both set; set one of them.')
  end
  if settings.text ~= nil then
    local kind = pandoc.utils.type(settings.text)
    if kind == 'Blocks' then
      return settings.text
    elseif kind == 'Inlines' then
      return pandoc.Blocks({ pandoc.Para(settings.text) })
    end
    return pandoc.read(tostring(settings.text), 'markdown').blocks
  end
  if settings.file == nil then
    return nil
  end
  local path = data_uri.from_document(pandoc.utils.stringify(settings.file))
  local file = io.open(path, 'r')
  if file == nil then
    ctx.stop('closing: the file of `file` does not exist: ' .. path .. '.')
  end
  local markdown = file:read('a')
  file:close()
  return pandoc.read(markdown, 'markdown').blocks
end

--- Build the closing model.
--- @param meta table Document metadata
--- @param settings boolean|table|nil `true` for the defaults, `false` or nil for no closing, or a table: `title`, `text` or `file`, `links`, `rights` (both lines), `copyright`, `licence`, `contacts` (each true by default), `shown` (`{ copyright, licence }`, the lines that the format shows elsewhere), and `authors` (the list of `authors.collect`, read from `meta` when absent).
--- @param ctx KitContext
--- @return KitClosing|nil
function M.model(meta, settings, ctx)
  if settings == nil or settings == false then
    return nil
  end
  if settings == true then
    settings = {}
  end
  if type(settings) ~= 'table' then
    ctx.stop('closing: accepts true, false or a map of options, not "' .. pandoc.utils.stringify(settings) .. '".')
  end
  local allowed = {}
  for _, key in ipairs(KEYS) do
    allowed[key] = true
  end
  for key in pairs(settings) do
    if not allowed[key] then
      ctx.stop(string.format('closing: unknown key `%s`; use %s.', tostring(key), table.concat(KEYS, ', ', 1, #KEYS - 2)))
    end
  end
  local model = {
    title = settings.title ~= nil and to_inlines(settings.title) or pandoc.Inlines(ctx.label('kit-closing-thanks')),
    content = content_of(settings, ctx),
    links = {},
    contacts = {},
  }
  local links = settings.links
  local kind = pandoc.utils.type(links)
  if links ~= nil and kind ~= 'List' and (type(links) ~= 'table' or kind == 'Inlines') then
    links = { links }
  end
  for _, link in ipairs(links or {}) do
    model.links[#model.links + 1] = to_inlines(link)
  end
  local shown = settings.shown or {}
  local rights = switch(settings, 'rights', ctx)
  local copyright, licence = slots.copyright_licence(meta)
  if rights and switch(settings, 'copyright', ctx) and not shown.copyright then
    model.copyright = copyright
  end
  if rights and switch(settings, 'licence', ctx) and not shown.licence then
    model.licence = licence
  end
  if model.copyright ~= nil or model.licence ~= nil then
    model.rights = pandoc.Inlines({})
    model.rights:extend(model.copyright or {})
    if model.copyright ~= nil and model.licence ~= nil then
      model.rights:insert(pandoc.LineBreak())
    end
    model.rights:extend(model.licence or {})
  end
  if switch(settings, 'contacts', ctx) then
    for _, author in ipairs(settings.authors or authors.collect(meta, ctx)) do
      if author.email ~= nil or author.orcid ~= nil then
        model.contacts[#model.contacts + 1] = {
          name = author.name, email = author.email, orcid = author.orcid, affiliations = {}, marks = {}, roles = {},
        }
      end
    end
  end
  return model
end

--- Write a list of links as a `ul` with `role="list"`: the style hides the
--- bullets, and some browsers then drop the list semantics.
--- @param links pandoc.Inlines[]
--- @return pandoc.Blocks
local function link_list(links)
  local blocks = pandoc.Blocks({ pandoc.RawBlock('html', '<ul role="list">') })
  for _, link in ipairs(links) do
    local inlines = pandoc.Inlines({ pandoc.RawInline('html', '<li>') })
    inlines:extend(link)
    inlines:insert(pandoc.RawInline('html', '</li>'))
    blocks:insert(pandoc.Plain(inlines))
  end
  blocks:insert(pandoc.RawBlock('html', '</ul>'))
  return blocks
end

--- Answer the parts of the closing after its heading, for HTML and the deck.
--- @param model KitClosing
--- @return pandoc.Blocks
local function html_parts(model)
  local blocks = pandoc.Blocks({})
  if model.content ~= nil then
    blocks:insert(pandoc.Div(model.content, pandoc.Attr('', { 'kit-closing-content' })))
  end
  if #model.links > 0 then
    blocks:insert(pandoc.Div(link_list(model.links), pandoc.Attr('', { 'kit-closing-links' })))
  end
  for _, part in ipairs({ 'copyright', 'licence' }) do
    if model[part] ~= nil then
      blocks:insert(pandoc.Div({ pandoc.Para(model[part]) }, pandoc.Attr('', { 'kit-closing-' .. part })))
    end
  end
  return blocks
end

--- Answer the closing section of an HTML page.
--- @param model KitClosing
--- @return pandoc.Div
function M.html(model)
  local blocks = pandoc.Blocks({
    pandoc.Header(2, model.title, pandoc.Attr('kit-closing-title', { 'unnumbered' })),
  })
  blocks:extend(html_parts(model))
  return pandoc.Div(blocks, pandoc.Attr('', { 'kit-closing' }))
end

--- Answer the closing slide of a deck: a level 2 heading and the parts.
--- @param model KitClosing
--- @param settings { classes: string[]|nil, attributes: table<string, string>|nil }|nil Classes and attributes of the slide heading
--- @return pandoc.Blocks
function M.deck(model, settings)
  settings = settings or {}
  local classes = { 'kit-closing', 'unnumbered' }
  for _, class in ipairs(settings.classes or {}) do
    classes[#classes + 1] = class
  end
  local blocks = pandoc.Blocks({
    pandoc.Header(2, model.title, pandoc.Attr('kit-closing', classes, settings.attributes or {})),
  })
  blocks:extend(html_parts(model))
  return blocks
end

--- Answer Typst content of inlines, or `none`.
--- @param inlines pandoc.Inlines|nil
--- @param into pandoc.Inlines Where to write
local function typst_content(inlines, into)
  if inlines == nil then
    into:insert(pandoc.RawInline('typst', 'none'))
    return
  end
  into:insert(pandoc.RawInline('typst', '['))
  into:extend(inlines)
  into:insert(pandoc.RawInline('typst', ']'))
end

--- Answer the Typst blocks that store the closing in the state
--- `kit-closing-data`, which `kit-closing-section` and `kit-closing-page`
--- read: title, content, links, copyright, licence, contacts and the labels
--- of the closing page.
--- @param model KitClosing
--- @param ctx KitContext
--- @return pandoc.Blocks
function M.typst(model, ctx)
  local raw = function(code) return pandoc.RawInline('typst', code) end
  local head = pandoc.Inlines({ raw('#kit-closing-data.update((title: [') })
  head:extend(model.title)
  head:insert(raw('], content: '))
  local blocks = pandoc.Blocks({})
  if model.content == nil then
    head:insert(raw('none'))
    blocks:insert(pandoc.Plain(head))
  else
    head:insert(raw('['))
    blocks:insert(pandoc.Plain(head))
    blocks:extend(model.content)
  end
  local tail = pandoc.Inlines({ raw((model.content ~= nil and ']' or '') .. ', links: (') })
  for _, link in ipairs(model.links) do
    typst_content(link, tail)
    tail:insert(raw(', '))
  end
  tail:insert(raw('), copyright: '))
  typst_content(model.copyright, tail)
  tail:insert(raw(', licence: '))
  typst_content(model.licence, tail)
  local labels = {}
  for _, key in ipairs({ 'contact', 'licence', 'colophon', 'typeset', 'fonts' }) do
    labels[key] = ctx.label('kit-closing-' .. key)
  end
  tail:insert(raw(', contacts: ' .. authors.typst(model.contacts, ctx) .. ', labels: ' .. escape.typst_literal(labels) .. '))'))
  blocks:insert(pandoc.Plain(tail))
  return blocks
end

return M
