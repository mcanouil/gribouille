--- Clip - Writer for formats without video
--- @module "clip-other"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Output of the clip shortcode for Typst, LaTeX, Word, PowerPoint and other formats.
--- @description Writes a `Clip` as Pandoc elements, so that the Pandoc writer
--- of each format does the work: the cover image with the short name as its
--- alternative text, linked to `href` when it is given, then the `figcaption`
--- line.

--- Load a sibling module from the same directory as this file.
--- The module is read by its file path, because `require` finds an absolute
--- path only in a Quarto render, and the unit tests run in `quarto pandoc lua`.
--- @param filename string The sibling module filename
--- @return table The loaded module
local function load_sibling(filename)
  local source = debug.getinfo(1, 'S').source:sub(2)
  local path = (source:match('(.*[/\\])') or '') .. filename
  if package.loaded[path] == nil then
    package.loaded[path] = dofile(path)
  end
  return package.loaded[path]
end

local core = load_sibling('clip-core.lua')

--- Report a clip that has no cover image.
--- With `strict`, it is an error.
--- @param clip Clip
local function _report_no_poster(clip)
  local message = string.format(
    'The clip %s has no cover image, and this format cannot show a video: the page shows its short name only. ' ..
    'Add poster=<image> to the shortcode.',
    core.where(clip))
  if clip.strict then
    core.stop(message)
  end
  core.warn(message)
end

--- Build the cover image of a clip.
--- Raises an error when the image file does not exist.
--- @param clip Clip A clip with a `poster`
--- @return pandoc.Image image
local function _image(clip)
  core.check_file(clip.poster, 'poster', clip)
  local attributes = {}
  if clip.width ~= nil then
    attributes.width = clip.width
  end
  if clip.height ~= nil then
    attributes.height = clip.height
  end
  return pandoc.Image(
    pandoc.Inlines(clip.aria_label or ''),
    core.url(clip.poster, clip),
    '',
    pandoc.Attr('', {}, attributes)
  )
end

--- Test that the output is PowerPoint.
--- The PowerPoint writer of Pandoc 3.14 moves the text that follows a picture
--- to a new slide, and keeps the text that comes before it on the same slide,
--- in the "Content with Caption" layout.
--- @return boolean
local function _is_powerpoint()
  local quarto_doc = rawget(_G, 'quarto') and quarto.doc
  return quarto_doc ~= nil and quarto_doc.is_format ~= nil and quarto_doc.is_format('pptx')
end

local M = {}

--- Write a clip as Pandoc blocks, for a format that cannot show a video.
--- With no cover image, it warns and gives the short name as text.
--- Raises an error when the cover image file does not exist, or when there is
--- no cover image and the clip is `strict`.
--- @param clip Clip A clip that `validate` accepts
--- @return pandoc.Blocks blocks
function M.render(clip)
  local content
  if clip.poster ~= nil then
    content = pandoc.Inlines({ _image(clip) })
  else
    _report_no_poster(clip)
    content = pandoc.Inlines(clip.aria_label or pandoc.path.filename(clip.src_rel))
  end
  if clip.href ~= nil then
    content = pandoc.Inlines({ pandoc.Link(content, clip.href) })
  end

  local blocks = pandoc.Blocks({ pandoc.Para(content) })
  if clip.figcaption ~= nil then
    local figcaption = pandoc.Para(pandoc.Inlines(clip.figcaption))
    if _is_powerpoint() then
      blocks:insert(1, figcaption)
    else
      blocks:insert(figcaption)
    end
  end
  return blocks
end

return M
