--- Atelier - Kit
--- @module "kit"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Reach the common modules and the context of Atelier.
--- @description Loads the common loader once and builds the one context of
--- Atelier: every message reads `[atelier] ...`, `ctx.stop` stops the render,
--- and `ctx.label` answers a label in the document language. A label that the
--- `language` metadata sets wins, so a document can replace a `kit-*` label
--- as it replaces a Quarto label; the other `kit-*` labels come from
--- `common/labels/`, and the `atelier-*` labels from the `language` files of
--- the format.

--- @type string Directory of the extension, with a trailing separator.
local HERE = debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './'

local loader = dofile(HERE .. 'common/lua/loader.lua')

local M = { loader = loader, dir = HERE }

--- Answer the page of a PDF export of a deck that holds a slide that matches
--- a selector.
--- @param slide string The selector of the slide, after `section`
--- @return string
function M.deck_print_page(slide)
  return 'html.print-pdf .reveal .pdf-page:has(> section' .. slide .. ')'
end

--- The selectors of the tokens of a deck. `light` holds the deck tokens:
--- `:root:root` wins over the `:root` rules of the theme and of the
--- plugins, whatever the order. `dark` holds the tokens of a dark slide.
--- `frame` holds them for the frame around a dark slide: Reveal.js puts
--- the `data-state` of the current slide on the viewport, and in a PDF
--- export the frame is the footer and the slide number of each page.
--- `dark_all` is the frame and the dark slide.
--- @type { light: string, dark: string, frame: string, dark_all: string }
M.DECK_SCOPES = {
  light = ':root:root',
  dark = '.reveal .slides section.dark',
  frame = '.' .. loader.common('deck').DARK_STATE
    .. ' .reveal > :is(.footer, .slide-number, .controls, .progress, .slide-menu-button, .slide-chalkboard-buttons),\n'
    .. M.deck_print_page('.dark') .. ' > :is(.footer, .slide-number)',
}
M.DECK_SCOPES.dark_all = M.DECK_SCOPES.frame .. ',\n' .. M.DECK_SCOPES.dark

--- @type boolean|nil Whether the project is a Quarto book, read once.
local project_in_book = nil

--- Answer whether the page is a chapter of a Quarto book. A filter does not
--- get `book` in the document metadata, so it also comes from the project
--- metadata.
--- @param meta table The document metadata
--- @return boolean
function M.in_book(meta)
  if meta.book ~= nil then
    return true
  end
  if project_in_book == nil then
    local project = loader.vendor('metadata').get_project_metadata()
    project_in_book = project ~= nil and project.book ~= nil
  end
  return project_in_book
end

--- @type KitLabels|nil Common labels of the document language, read on first use.
local common_labels = nil

--- Answer the common labels of the document language. The language is read
--- on first use, inside a filter function, where `quarto.metadata` holds it.
--- @return KitLabels
local function labels()
  if common_labels == nil then
    local lang = quarto.metadata.get('lang')
    common_labels = loader.common('labels').load(
      { HERE .. 'common/labels' },
      lang ~= nil and pandoc.utils.stringify(lang) or nil
    )
  end
  return common_labels
end

--- Answer the output format family.
--- In Quarto, `is_format('html')` is true for Reveal.js too.
--- @return 'revealjs'|'html'|'typst'|nil
function M.output_format()
  if quarto.doc.is_format('revealjs') then
    return 'revealjs'
  elseif quarto.doc.is_format('html') then
    return 'html'
  elseif quarto.doc.is_format('typst') then
    return 'typst'
  end
  return nil
end

--- @type KitContext The context of Atelier.
M.ctx = loader.common('context').new({
  name = 'atelier',
  labels = {
    get = function(key)
      local value = (quarto.doc.language or {})[key]
      if type(value) == 'string' then
        return value
      end
      return labels().get(key)
    end,
  },
})

--- Answer every common label in the document language, where a `language`
--- value wins as in `ctx.label`.
--- @return table<string, string>
function M.labels()
  local all = {}
  for key in pairs(labels().all()) do
    all[key] = M.ctx.label(key)
  end
  return all
end

--- Write the data as a JSON script element. Every `<` is escaped, so the
--- text cannot open a comment or a tag inside the script.
--- @param id string The element id
--- @param data table The data
--- @return string
function M.json_script(id, data)
  local json = quarto.json.encode(data):gsub('<', '\\u003c')
  return '<script id="' .. id .. '" type="application/json">' .. json .. '</script>'
end

--- Answer the closing model of a page from `extensions.atelier.closing`:
--- `true`, or a map with `title`, `text` or `file`, `links`, `copyright` and
--- `licence`.
--- @param meta table Document metadata
--- @param settings table Settings that the format adds, such as `authors` and `shown`
--- @return KitClosing|nil Nil when the page sets no closing
function M.closing(meta, settings)
  local options = meta.extensions and meta.extensions.atelier
  local value = options and options.closing
  if value == nil or value == false then
    return nil
  end
  local is_table = pandoc.utils.type(value) == 'table'
  if value ~= true and not is_table then
    return loader.common('closing').model(meta, value, M.ctx)
  end
  local merged = {}
  if is_table then
    for key, item in pairs(value) do
      merged[key] = item
    end
  end
  for key, item in pairs(settings) do
    merged[key] = item
  end
  return loader.common('closing').model(meta, merged, M.ctx)
end

--- Answer the photo file of an author relative to the folder of the
--- document, as an HTML page and a Typst document read it, or nil when the
--- author has no photo that can be shown.
--- @param author KitAuthor
--- @return string|nil
function M.photo_path(author)
  if author.photo_path == nil then
    return nil
  end
  if quarto.doc.input_file == nil or not pandoc.path.is_absolute(author.photo_path) then
    return author.photo_path
  end
  return pandoc.path.make_relative(author.photo_path, pandoc.path.directory(quarto.doc.input_file), true)
end

return M
