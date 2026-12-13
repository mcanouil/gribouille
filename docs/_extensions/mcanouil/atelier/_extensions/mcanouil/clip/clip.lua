--- Clip - Shortcode
--- @module "clip"
--- @license MIT License
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Shortcode handler for clip.
--- @description Embed short, silent, accessible video clips in Quarto, with a cover image for formats without video.

--- Extension name constant
local EXTENSION_NAME = 'clip'

--- Load required modules
local log = require(quarto.utils.resolve_path('_vendor/quarto-lua-modules/logging.lua'):gsub('%.lua$', ''))
local core = require(quarto.utils.resolve_path('clip-core.lua'):gsub('%.lua$', ''))
local html_writer = require(quarto.utils.resolve_path('clip-html.lua'):gsub('%.lua$', ''))
local other_writer = require(quarto.utils.resolve_path('clip-other.lua'):gsub('%.lua$', ''))

--- Answer the empty result that fits where the shortcode is written.
--- @param context string `block`, `inline` or `text`
--- @return pandoc.Null|pandoc.Inlines|string
local function empty_result(context)
  if context == 'text' then
    return ''
  end
  if context == 'inline' then
    return pandoc.Inlines({})
  end
  return pandoc.Null()
end

--- Shortcode handler for clip.
--- An error is logged, and the clip is left out of the page.
--- @param args table Positional arguments: the bare flags, and the clip file when `src` is not written
--- @param kwargs table Named keyword arguments
--- @param meta table Document metadata
--- @param _raw_args table Arguments as written
--- @param context string `block`, `inline` or `text`
--- @return pandoc.Block|pandoc.Inlines|string
local function shortcode_handler(args, kwargs, meta, _raw_args, context)
  if context ~= 'block' then
    log.log_error(
      EXTENSION_NAME,
      string.format(
        'The clip shortcode in "%s" is written inside a line of text: inline use is not supported. ' ..
        'Write the shortcode in a paragraph of its own, with an empty line before and after it. Usage: %s',
        core.page(), core.USAGE
      )
    )
    return empty_result(context)
  end

  local input_dir = pandoc.path.directory(quarto.doc.input_file)
  local ok, result = pcall(function()
    local clip = core.parse(args, kwargs, meta, input_dir)
    core.validate(clip)
    if quarto.doc.is_format('html:js') then
      return html_writer.render(clip)
    end
    return other_writer.render(clip)
  end)
  if not ok then
    log.log_error(EXTENSION_NAME, tostring(result))
    return empty_result(context)
  end

  return result
end

return {
  ['clip'] = shortcode_handler
}
