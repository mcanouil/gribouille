--- @module "motifs"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Geometry of the corner motifs, as SVG and as Typst
--- @description Each motif is a set of flat shapes in a 100 by 100 view box,
--- drawn for the top right corner, each with the opacity it has on a dark
--- surface. A `rect` has `x`, `y` and `size`; a `quarter` has the corner `x`,
--- `y` of its right angle and the radius `r`, with its arc to the top right;
--- a `circle` has its centre `x`, `y` and the radius `r`; a `polygon` has its
--- corners in `points` as x, y pairs. A motif only decorates.

local M = {}

--- Round a number to two decimals.
--- @param value number
--- @return number
local function round(value)
  return math.floor(value * 100 + 0.5) / 100
end

--- Write a number with no trailing zeros, such as `74.4` or `12`.
--- @param value number
--- @return string
local function number(value)
  return string.format('%g', round(value))
end

--- Answer the cells of the four-column grid of `steps` and `quadrants`:
--- 4, 3, 2 and 1 cells from the corner.
--- @param make fun(i: integer, j: integer, opacity: number): table Shape of the cell in column `i` and row `j`
--- @return table[]
local function grid(make)
  local shapes = {}
  for i = 0, 3 do
    for j = 0, 3 - i do
      shapes[#shapes + 1] = make(i, j, round(math.max(0.75 - 0.16 * (i + j), 0.08)))
    end
  end
  return shapes
end

--- @type table<string, fun(): table[]>
local GEOMETRY = {
  dots = function()
    local shapes = {}
    for i = 0, 9 do
      for j = 0, 9 do
        local opacity = 0.75 - math.sqrt(i * i + j * j) * 0.085
        if opacity > 0.04 then
          shapes[#shapes + 1] = { kind = 'circle', x = 96 - 7 * i, y = 4 + 7 * j, r = 1.3, opacity = round(opacity) }
        end
      end
    end
    return shapes
  end,
  facets = function()
    return {
      { kind = 'polygon', points = { 100, 0, 38, 0, 100, 62 }, opacity = 0.18 },
      { kind = 'polygon', points = { 100, 0, 62, 0, 100, 40 }, opacity = 0.3 },
      { kind = 'polygon', points = { 100, 0, 80, 0, 100, 46 }, opacity = 0.22 },
      { kind = 'polygon', points = { 100, 0, 52, 0, 86, 20 }, opacity = 0.26 },
      { kind = 'polygon', points = { 100, 0, 88, 0, 100, 18 }, opacity = 0.55 },
    }
  end,
  quadrants = function()
    return grid(function(i, j, opacity)
      return { kind = 'quarter', x = round(88 - 13.6 * i), y = round(13.6 * j + 12), r = 12, opacity = opacity }
    end)
  end,
  ribbon = function()
    local shapes = {}
    for _, band in ipairs({ { 0, 12, 0.55 }, { 16, 22, 0.35 }, { 26, 29, 0.25 } }) do
      local a, b = band[1], band[2]
      shapes[#shapes + 1] = {
        kind = 'polygon', points = { 40 + a, 0, 40 + b, 0, 100, 60 - b, 100, 60 - a }, opacity = band[3],
      }
    end
    return shapes
  end,
  steps = function()
    return grid(function(i, j, opacity)
      return { kind = 'rect', x = 88 - 13 * i, y = 13 * j, size = 12, opacity = opacity }
    end)
  end,
}

--- @type table<string, string> Token that paints each kind of shape when no paint is given.
local KIND_TOKEN = { rect = 'accent', quarter = 'accent-high', circle = 'accent-high' }

--- Stop on an unknown motif name.
--- @param name string
--- @param ctx KitContext|nil
local function check(name, ctx)
  if GEOMETRY[name] == nil then
    local message = string.format('unknown motif "%s"; use one of %s.', tostring(name), table.concat(M.names(), ', '))
    if ctx ~= nil then
      ctx.stop(message)
    end
    assert(false, message)
  end
end

--- @return string[] Motif names, sorted.
function M.names()
  local names = {}
  for name in pairs(GEOMETRY) do
    names[#names + 1] = name
  end
  table.sort(names)
  return names
end

--- Answer the shapes of a motif in its unit box.
--- @param name string Motif name
--- @param ctx KitContext|nil Context of the message for an unknown name
--- @return table[]
function M.shapes(name, ctx)
  check(name, ctx)
  return GEOMETRY[name]()
end

--- Answer a motif as inline SVG, hidden from assistive technology.
--- With no `paint`, polygons take a gradient of `--kit-accent-high`,
--- `--kit-accent` and `--kit-accent-low`, rectangles `--kit-accent`, and the
--- other shapes `--kit-accent-high`.
--- @param name string Motif name
--- @param settings { paint: string|nil, suffix: string|nil, class: string|nil }|nil
---   `paint`: one CSS colour for every shape, such as `#000` for a mask.
---   `suffix`: suffix of the SVG identifiers, for a page with more than one copy.
---   `class`: more classes of the `svg` element.
--- @param ctx KitContext|nil
--- @return string SVG markup
function M.svg(name, settings, ctx)
  settings = settings or {}
  local shapes = M.shapes(name, ctx)
  local gradient = 'kit-motif-' .. name .. '-fill' .. (settings.suffix and ('-' .. settings.suffix) or '')
  local classes = 'kit-motif kit-motif-' .. name .. (settings.class and (' ' .. settings.class) or '')
  local parts = {
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" preserveAspectRatio="xMaxYMin slice" class="'
      .. classes .. '" data-motif="' .. name .. '" aria-hidden="true" focusable="false">',
  }
  local needs_gradient = false
  for _, shape in ipairs(shapes) do
    needs_gradient = needs_gradient or (shape.kind == 'polygon' and settings.paint == nil)
  end
  if needs_gradient then
    parts[#parts + 1] = '<defs><linearGradient id="' .. gradient .. '" x1="0" y1="0" x2="1" y2="1">'
      .. '<stop offset="0" style="stop-color: var(--kit-accent-high)"/>'
      .. '<stop offset="0.55" style="stop-color: var(--kit-accent)"/>'
      .. '<stop offset="1" style="stop-color: var(--kit-accent-low)"/>'
      .. '</linearGradient></defs>'
  end
  for _, shape in ipairs(shapes) do
    local fill
    if settings.paint ~= nil then
      fill = 'fill="' .. settings.paint .. '"'
    elseif shape.kind == 'polygon' then
      fill = 'fill="url(#' .. gradient .. ')"'
    else
      fill = 'style="fill: var(--kit-' .. KIND_TOKEN[shape.kind] .. ')"'
    end
    local tail = ' ' .. fill .. ' opacity="' .. number(shape.opacity) .. '"/>'
    if shape.kind == 'rect' then
      parts[#parts + 1] = string.format('<rect x="%s" y="%s" width="%s" height="%s"',
        number(shape.x), number(shape.y), number(shape.size), number(shape.size)) .. tail
    elseif shape.kind == 'quarter' then
      parts[#parts + 1] = string.format('<path d="M%s %sV%sA%s %s 0 0 1 %s %sZ"',
        number(shape.x), number(shape.y), number(shape.y - shape.r), number(shape.r), number(shape.r),
        number(shape.x + shape.r), number(shape.y)) .. tail
    elseif shape.kind == 'circle' then
      parts[#parts + 1] = string.format('<circle cx="%s" cy="%s" r="%s"',
        number(shape.x), number(shape.y), number(shape.r)) .. tail
    else
      local path = {}
      for i = 1, #shape.points, 2 do
        path[#path + 1] = (i == 1 and 'M' or 'L') .. number(shape.points[i]) .. ' ' .. number(shape.points[i + 1])
      end
      parts[#parts + 1] = '<path d="' .. table.concat(path, ' ') .. ' Z"' .. tail
    end
  end
  parts[#parts + 1] = '</svg>'
  return table.concat(parts)
end

--- Answer the shapes of a motif as a Typst array of dictionaries, for `kit-motif`.
--- @param name string Motif name
--- @param ctx KitContext|nil
--- @return string Typst array literal
function M.typst(name, ctx)
  local items = {}
  for _, shape in ipairs(M.shapes(name, ctx)) do
    local fields = { 'kind: "' .. shape.kind .. '"' }
    for _, key in ipairs({ 'x', 'y', 'size', 'r', 'opacity' }) do
      if shape[key] ~= nil then
        fields[#fields + 1] = key .. ': ' .. number(shape[key])
      end
    end
    if shape.points ~= nil then
      local points = {}
      for i, value in ipairs(shape.points) do
        points[i] = number(value)
      end
      fields[#fields + 1] = 'points: (' .. table.concat(points, ', ') .. ')'
    end
    items[#items + 1] = '(' .. table.concat(fields, ', ') .. ')'
  end
  return '(' .. table.concat(items, ', ') .. ',)'
end

--- Answer the least x of a shape inside a horizontal band, or nil when the
--- shape is not in the band.
--- @param shape table
--- @param top number
--- @param bottom number
--- @return number|nil
local function left_in_band(shape, top, bottom)
  if shape.kind == 'rect' then
    if shape.y < bottom and shape.y + shape.size > top then
      return shape.x
    end
  elseif shape.kind == 'quarter' then
    if shape.y - shape.r < bottom and shape.y > top then
      return shape.x
    end
  elseif shape.kind == 'circle' then
    local gap = 0
    if shape.y < top or shape.y > bottom then
      gap = math.min(math.abs(top - shape.y), math.abs(bottom - shape.y))
    end
    if gap < shape.r then
      return shape.x - math.sqrt(shape.r * shape.r - gap * gap)
    end
  else
    local p, least = shape.points, nil
    local function keep(x)
      if least == nil or x < least then
        least = x
      end
    end
    local count = #p / 2
    for i = 1, count do
      local x1, y1 = p[2 * i - 1], p[2 * i]
      local j = i % count + 1
      local x2, y2 = p[2 * j - 1], p[2 * j]
      if y1 >= top and y1 <= bottom then
        keep(x1)
      end
      for _, edge in ipairs({ top, bottom }) do
        if y1 ~= y2 and (edge - y1) * (edge - y2) <= 0 then
          keep(x1 + (x2 - x1) * (edge - y1) / (y2 - y1))
        end
      end
    end
    return least
  end
  return nil
end

--- Answer, per line band, the free width: the distance from the left edge of
--- the unit box to the first shape in the band, or 100 when no shape is in it.
--- @param name string Motif name
--- @param lines { top: number, bottom: number }[] Bands in view box units, from the top edge
--- @param ctx KitContext|nil
--- @return number[] Free width of each band, in view box units
function M.clearance(name, lines, ctx)
  local shapes = M.shapes(name, ctx)
  local result = {}
  for index, line in ipairs(lines) do
    local free = 100
    for _, shape in ipairs(shapes) do
      local left = left_in_band(shape, line.top, line.bottom)
      if left ~= nil and left < free then
        free = left
      end
    end
    result[index] = math.max(0, round(free))
  end
  return result
end

return M
