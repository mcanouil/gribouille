--- @module "loader"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Load common modules and vendored modules by path
--- @description Common modules load each other, and the vendored
--- `quarto-lua-modules` files, by file path. Each module is read once and kept
--- in `package.loaded` under its path, so every caller shares one instance.
--- The vendored files sit in `_vendor/quarto-lua-modules/` when an extension
--- vendors more than one source, and in `_vendor/` otherwise.

--- @type string Directory of this file, with a trailing separator.
local HERE = debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './'

--- @type string Directory of the extension, with a trailing separator.
local EXTENSION_DIR = HERE .. '../../'

--- @type string[] Directories that can hold the vendored modules.
local VENDOR_DIRS = {
  EXTENSION_DIR .. '_vendor/quarto-lua-modules/',
  EXTENSION_DIR .. '_vendor/',
}

local M = {}

--- Answer whether a file exists.
--- @param path string File path
--- @return boolean
local function exists(path)
  local file = io.open(path, 'r')
  if file == nil then
    return false
  end
  file:close()
  return true
end

--- Load a file once, and keep it under its path.
--- @param path string File path
--- @return table Module
local function load(path)
  if package.loaded[path] == nil then
    package.loaded[path] = dofile(path)
  end
  return package.loaded[path]
end

--- Load a common module.
--- @param name string Module name, for example `palette`
--- @return table Module
function M.common(name)
  local path = HERE .. name .. '.lua'
  assert(exists(path), string.format('common module "%s" is missing; expected %s.', name, path))
  return load(path)
end

--- Load a vendored `quarto-lua-modules` module.
--- @param name string Module name, for example `colour`
--- @return table Module
function M.vendor(name)
  for _, dir in ipairs(VENDOR_DIRS) do
    local path = dir .. name .. '.lua'
    if exists(path) then
      return load(path)
    end
  end
  assert(false, string.format(
    'vendored module "%s" is missing; add it to _dependencies.yml and run vendor.sh (looked in %s).',
    name, table.concat(VENDOR_DIRS, ' and ')))
end

--- Directory of the `common/` folder, with a trailing separator.
--- @return string
function M.common_dir()
  return HERE .. '../'
end

return M
