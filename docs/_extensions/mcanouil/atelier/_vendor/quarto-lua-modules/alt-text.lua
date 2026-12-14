--- MC Alt Text - Warnings for figures and images that have no alt text
--- @module "alt-text"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil

local M = {}

-- ============================================================================
-- CHECKS
-- ============================================================================

--- Check if an image has alt text.
--- An image has alt text when it sets `fig-alt` or `alt`, or when its
--- description (the caption of a Pandoc image) is not empty.
--- @param image pandoc.Image The image to check
--- @return boolean True when the image has alt text
--- @usage local ok = M.has_alt(pandoc.Image('A cat', 'cat.png')) -- returns true
function M.has_alt(image)
  for _, key in ipairs({ 'fig-alt', 'alt' }) do
    local value = image.attributes[key]
    if value ~= nil and value ~= '' then
      return true
    end
  end
  return #image.caption > 0
end

--- Build the warning for a figure or an image that has no alt text.
--- @param name string Identifier of the figure, or source of the image
--- @param prefix string Name of the extension, shown in brackets before the message
--- @return string The warning text
--- @usage local text = M.message('fig-plot', 'my-ext') -- '[my-ext] Figure "fig-plot" has no alt text. Add fig-alt.'
function M.message(name, prefix)
  return string.format('[%s] Figure "%s" has no alt text. Add fig-alt.', prefix, name)
end

-- ============================================================================
-- FILTER
-- ============================================================================

--- Create a filter that warns once for each figure or image with no alt text.
--- A figure is named by its identifier, and an image outside a figure by its
--- identifier or its source. An image inside a figure is checked once, with
--- the figure. Each call returns a filter with its own state.
--- @param prefix string Name of the extension, shown in each warning
--- @return table Pandoc filter with `Figure`, `FloatRefTarget` and `Image`
--- @usage return { M.filter('my-ext') }
function M.filter(prefix)
  if type(prefix) ~= 'string' or prefix == '' then
    error('alt-text.filter: the prefix must be the name of the extension, for example "my-ext".', 2)
  end

  --- @type table<string, boolean> Names already reported.
  local reported = {}

  local function name_of(identifier, source)
    return identifier ~= '' and identifier or source
  end

  local function check(image, name)
    if M.has_alt(image) or reported[name] then
      return
    end
    reported[name] = true
    quarto.log.warning(M.message(name, prefix))
  end

  local check_figure

  --- Check the images of a float. A nested float is checked under its own name.
  function check_figure(figure)
    local content = figure.content
    local float_alt = figure.attributes and figure.attributes['fig-alt']
    if content == nil or (float_alt ~= nil and float_alt ~= '') then
      return nil, false
    end
    local walkable = pandoc.utils.type(content) == 'Blocks' and pandoc.Div(content) or content
    walkable:walk({
      traverse = 'topdown',
      Figure = check_figure,
      FloatRefTarget = check_figure,
      Image = function(image)
        check(image, name_of(figure.identifier, image.src))
      end,
    })
    -- The float checked its images, so the main walk skips them.
    return nil, false
  end
  local function check_image(image)
    check(image, name_of(image.identifier, image.src))
    return nil
  end

  return {
    traverse = 'topdown',
    Figure = check_figure,
    FloatRefTarget = check_figure,
    Image = check_image,
  }
end

-- ============================================================================
-- MODULE EXPORT
-- ============================================================================

return M
