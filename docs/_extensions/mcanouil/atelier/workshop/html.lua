--- Atelier - Workshop HTML Writer
--- @module "workshop/html"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Write the workshop data of an HTML page.
--- @description Writes one JSON block into the head of each HTML page. It
--- holds the mode, the project offset, the translated labels, and, in
--- workshop mode, the page duration, the sidebar that lists
--- the page, and the durations of every page in that sidebar. A workshop
--- page also gets the
--- `atelier-workshop` class on `<html>`, and a
--- workshop page that no listed
--- sidebar holds also gets `atelier-workshop-unlisted`.
--- Every page gets the block geometry of `palette.geometry` as custom
--- properties, which `html/workshop.scss` reads.

local atelier = require(quarto.utils.resolve_path('kit.lua'):gsub('%.lua$', ''))
local core = require(quarto.utils.resolve_path('workshop/core.lua'):gsub('%.lua$', ''))
local palette = require(quarto.utils.resolve_path('palette.lua'):gsub('%.lua$', ''))

local M = {}

--- The block geometry of a preset, as CSS declarations.
--- @param preset string The preset
--- @return string
local function geometry_declarations(preset)
  local geometry = palette.geometry(preset)
  return string.format(
    '--atelier-block-radius: %gpx; --atelier-checkpoint-bar: %gpx;',
    geometry['block-radius'],
    geometry['checkpoint-bar']
  )
end

--- Write the block geometry into the head.
local function publish_geometry()
  local light, dark = palette.preset('light'), palette.preset('dark')
  local style = ':root { ' .. geometry_declarations(light) .. ' }'
  if geometry_declarations(dark) ~= geometry_declarations(light) then
    style = style .. ' body.quarto-dark { ' .. geometry_declarations(dark) .. ' }'
  end
  quarto.doc.include_text('in-header', '<style>' .. style .. '</style>')
end

--- Add the workshop data block to the head, the block geometry, and the
--- title-block labels of a workshop page.
--- @param meta table The document metadata
--- @param model table The page model of `core.page`
--- @return table|nil The changed metadata, or nil when the page changes none
function M.publish(meta, model)
  publish_geometry()
  local data = {
    mode = model.mode,
    offset = quarto.project.offset or '',
    labels = model.labels,
  }
  local changed = nil
  if model.mode == core.MODE_WORKSHOP then
    changed = meta
    data.duration = model.duration
    local course = core.course(model)
    if course.listed then
      data.listed = true
      data.sidebar = course.sidebar
      data.durations = course.durations
    end
    local classes = '"atelier-workshop"'
    if not course.listed then
      classes = classes .. ', "atelier-workshop-unlisted"'
    end
    quarto.doc.include_text(
      'in-header',
      '<script>document.documentElement.classList.add(' .. classes .. ');</script>'
    )
    core.apply_title_labels(meta, model.labels)
  end
  quarto.doc.include_text(
    'in-header',
    atelier.json_script('atelier-workshop', data)
  )
  return changed
end

return M
