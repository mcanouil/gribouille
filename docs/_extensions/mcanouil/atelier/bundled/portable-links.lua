--- Atelier - Bundled portable-links
--- @module "bundled/portable-links"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Run the bundled portable-links filter, unless the project has its own copy.
--- @description Atelier names this wrapper in place of the bundled extension,
--- so a project that keeps its own copy of portable-links runs that copy only.
--- The filter rewrites links to the pages of a website, so it runs in a
--- website or book project only. A document outside a website has no pages to link to,
--- and the filter warns about that on every render. Without project metadata,
--- the filter runs, as it did before.
--- Remove when: never.

local embedded = require(quarto.utils.resolve_path('../_vendor/quarto-lua-modules/embedded.lua'):gsub('%.lua$', ''))
local meta_mod = require(quarto.utils.resolve_path('../_vendor/quarto-lua-modules/metadata.lua'):gsub('%.lua$', ''))
local file = quarto.utils.resolve_path('../_extensions/mcanouil/portable-links/portable-links.lua')
local project = meta_mod.get_project_metadata()
if project ~= nil and project.website == nil and project.book == nil then
  return {}
end
return embedded.load('portable-links', file)
