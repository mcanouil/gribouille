--- Atelier - Bundled typst-render
--- @module "bundled/typst-render"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Run the bundled typst-render filter, unless the project has its own copy.
--- @description Atelier names this wrapper in place of the bundled extension,
--- so a project that keeps its own copy of typst-render runs that copy only.
--- The bundled filter runs before code-window, which wraps each `typst`
--- block, so the module warns when a project copy runs after code-window.
--- Remove when: never.

local embedded = require(quarto.utils.resolve_path('../_vendor/quarto-lua-modules/embedded.lua'):gsub('%.lua$', ''))
local file = quarto.utils.resolve_path('../_extensions/mcanouil/typst-render/typst-render.lua')
return embedded.load('typst-render', file, { before = { 'code-window' } })
