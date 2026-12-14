--- Atelier - Workshop Reveal.js Writer
--- @module "workshop/revealjs"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Write the workshop data of a Reveal.js deck.
--- @description In workshop mode, the title slide gets the session duration
--- and the workshop labels.

local kit = require(quarto.utils.resolve_path('kit.lua'):gsub('%.lua$', ''))
local core = require(quarto.utils.resolve_path('workshop/core.lua'):gsub('%.lua$', ''))
local workshop = kit.loader.common('workshop')

local M = {}

--- Set the workshop labels and the duration of the title slide in workshop
--- mode.
--- @param meta table The document metadata
--- @param model table The page model of `core.page`
--- @return table The changed metadata
function M.publish(meta, model)
  if model.mode ~= core.MODE_WORKSHOP then
    return meta
  end
  core.apply_title_labels(meta, model.labels)
  if model.duration ~= nil then
    meta['atelier-duration'] = pandoc.MetaInlines(pandoc.Inlines(workshop.format_duration(model.duration, kit.ctx)))
  end
  return meta
end

return M
