--- Atelier - Site Logos
--- @module "logo"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Find the website and the logos of its navbar and sidebars.
--- @description The logo of a document comes from `_vendor/quarto-kit/logo.lua`. A
--- website carries its own logos, in the navbar and in each sidebar, each
--- with its `logo-alt`. A filter does not get `website` in the document
--- metadata, so it comes from the project metadata that Quarto writes for the
--- render.

local atelier = require(quarto.utils.resolve_path('kit.lua'):gsub('%.lua$', ''))
local meta_mod = atelier.loader.vendor('metadata')
local common = atelier.loader.common('logo')
local text = atelier.loader.vendor('string').to_string

local M = {}

--- The `website` map of the project, read once per render: false when the
--- document is not in a website.
--- @type table|false|nil
local website_cache

--- Answer the `website` map of the project.
--- @return table|nil
local function project_website()
  if website_cache == nil then
    local project = meta_mod.get_project_metadata()
    website_cache = project and project.website or false
  end
  return website_cache or nil
end

--- Answer true when the document belongs to a website.
--- @return boolean
function M.in_website()
  return project_website() ~= nil
end

--- Answer the `title` of the website, or nil outside a website or when it is
--- empty.
--- @return string|nil
function M.site_title()
  local website = project_website()
  return website and text(website.title) or nil
end

--- Answer a path without its leading `./`, `../` or `/`, to compare two
--- spellings of one path.
--- @param path string
--- @return string
local function bare(path)
  return (path:gsub('^[./\\]+', ''))
end

--- Give a logo the alt text of the brand logo that has the same image.
--- With a size name such as `medium`, Quarto writes the paths of the brand
--- logo into the project metadata and drops the alt text, which a brand can
--- set on the dark image alone.
--- @param found KitLogo
--- @return KitLogo
local function with_brand_alt(found)
  if found.alt ~= nil or quarto.brand == nil or quarto.brand.get_logo == nil then
    return found
  end
  for _, size in ipairs(common.SIZES) do
    local light = quarto.brand.get_logo('light', size)
    local dark = quarto.brand.get_logo('dark', size)
    local brand = common.from_source({
      light = light and { path = light.path, alt = light.alt },
      dark = dark and { path = dark.path, alt = dark.alt },
    }, nil)
    if brand ~= nil and bare(brand.light) == bare(found.light) then
      found.alt = brand.alt
      return found
    end
  end
  return found
end

--- Answer every logo of a website: the logo of the navbar, then the logo
--- of each sidebar (`website.sidebar` is one sidebar or a list), each with
--- its `logo-alt`. Paths are as the project metadata gives them.
--- @return KitLogo[]
function M.site_logos()
  local website = project_website()
  local logos = {}
  if website == nil then
    return logos
  end
  -- A navbar or a sidebar can be `false`, which has no logo.
  local add = function(source)
    if type(source) ~= 'table' then
      return
    end
    local found = common.from_source(source.logo, text(source['logo-alt']))
    if found ~= nil then
      logos[#logos + 1] = with_brand_alt(found)
    end
  end
  add(website.navbar)
  local sidebars = website.sidebar
  if type(sidebars) == 'table' and sidebars.logo == nil and #sidebars > 0 then
    for _, sidebar in ipairs(sidebars) do
      add(sidebar)
    end
  else
    add(sidebars)
  end
  return logos
end

return M
