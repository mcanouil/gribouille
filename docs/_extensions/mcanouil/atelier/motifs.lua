--- Atelier - Motifs
--- @module "motifs"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief The corner motif of each preset, its size and its CSS values.
--- @description The geometry of each motif comes from
--- `common/lua/motifs.lua`. Reveal.js draws a motif as a CSS mask from
--- `M.mask`, in a colour from the palette; the HTML title block draws the
--- SVG that `atelier-html-parts.lua` writes, and Typst draws the shapes that
--- `atelier-typst.lua` writes. A motif only decorates.

local HERE = debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './'

local common = dofile(HERE .. 'common/lua/loader.lua').common('motifs')

local M = {}

--- The factor of every opacity of a motif on a light surface. On a dark
--- surface the opacities stay as they are.
--- @type number
M.LIGHT_OPACITY = 0.85

--- The size of the motif, as a fraction of the width of its surface. `title`
--- is for the title surfaces (the title slide and the first page of the PDF),
--- `large` for the section slides and the chapter dividers. The HTML title
--- block sizes its motif with `$kit-motif-size` of `common/scss/title-block.scss`.
--- @type { title: number, large: number }
M.RATIO = { title = 0.21, large = 0.45 }

--- The motif of each preset.
--- @type table<string, string>
local PRESET_MOTIFS = {
  default = 'steps',
  quarto = 'quadrants',
  terminal = 'dots',
}

--- Answer the motif of a preset.
--- @param preset string `default`, `quarto` or `terminal`
--- @return string The motif name
function M.name(preset)
  return PRESET_MOTIFS[preset] or PRESET_MOTIFS.default
end

--- Answer an SVG as a `url("data:image/svg+xml,...")` value.
--- @param markup string
--- @return string
local function data_url(markup)
  local encoded = markup:gsub('[^%w%-%._~/:=,]', function(char)
    return string.format('%%%02X', string.byte(char))
  end)
  return 'url("data:image/svg+xml,' .. encoded .. '")'
end

--- Answer the CSS value that draws a motif as a mask. In a box that is lower
--- than it is wide, the motif keeps its width and its top right corner, and
--- loses its bottom: the deck float ends at the bottom of the slide content.
--- @param name string A motif name of `M.name`
--- @return string Such as `url("data:image/svg+xml,...")`
function M.mask(name)
  return M.image(name, '#000')
end

--- Answer the CSS value that draws a motif as an image, with every shape in
--- `paint` at its own opacity. The print export draws it in place of the mask.
--- @param name string A motif name of `M.name`
--- @param paint string A CSS colour
--- @return string Such as `url("data:image/svg+xml,...")`
function M.image(name, paint)
  return data_url(common.svg(name, { paint = paint }))
end

return M
