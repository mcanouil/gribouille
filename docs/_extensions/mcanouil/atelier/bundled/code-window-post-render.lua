--- Atelier - Bundled code-window post-render
--- @module "bundled/code-window-post-render"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Run the bundled code-window post-render filter, unless the project has its own copy.
--- @description Atelier names this wrapper in place of the post-render filter
--- of the bundled extension, so a project that keeps its own copy of code-window
--- runs that copy only. The filter marks a window that holds a derived
--- filename with `code-window-auto`, which `html/workshop.scss` and
--- `_vendor/quarto-kit/code-blocks.html` read.
--- Remove when: never.

local embedded = require(quarto.utils.resolve_path('../_vendor/quarto-lua-modules/embedded.lua'):gsub('%.lua$', ''))
local file = quarto.utils.resolve_path('../_extensions/mcanouil/code-window/post-render.lua')
return embedded.load('code-window', file)
