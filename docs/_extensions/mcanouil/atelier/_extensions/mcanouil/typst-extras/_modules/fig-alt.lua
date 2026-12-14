--- Typst Extras - Figure alt text
--- @module "fig-alt"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @version 0.0.0
--- @brief Keep the `fig-alt` text of an image in Typst.
--- @description Copies the `fig-alt` attribute of an image into `alt` when the image has no `alt` of its own.

-- Quarto drops `fig-alt` in Typst for an image with `fig-align` and no
-- caption, so the PDF/UA-1 compile stops on an image with no alt text. This
-- copies `fig-alt` into `alt`, which Quarto keeps.
-- Upstream: https://github.com/quarto-dev/quarto-cli/issues/14187
-- Remove when: the minimum Quarto version includes the fix.

local M = {}

--- Give an image its `fig-alt` text as `alt` when it has no `alt` of its own.
--- @param image pandoc.Image
--- @return pandoc.Image|nil
local function keep_figure_alt(image)
  local alt = image.attributes['fig-alt']
  if alt == nil or alt == '' or image.attributes['alt'] ~= nil then
    return nil
  end
  image.attributes['alt'] = alt
  return image
end

--- Copy `fig-alt` into `alt` on every image that has no `alt`.
--- @param doc pandoc.Pandoc The document
--- @param config table The normalised `typst-extras` options
--- @return pandoc.Pandoc
function M.apply(doc, config)
  return doc:walk({ Image = keep_figure_alt })
end

return M
