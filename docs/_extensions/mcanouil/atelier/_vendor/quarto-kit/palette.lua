--- @module "palette"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Colour tokens of one scheme, with every text pair held at the goal
--- @description Resolves the `kit` colour tokens of one scheme from a preset
--- file or from three base colours, derives the tokens that the source leaves
--- out, and lifts each foreground that fails its contrast goal on one of its
--- backgrounds. A lift mixes the foreground towards black on a light
--- background, or towards white on a dark one, one percent at a time, until
--- the pair passes on every background. A failing pair never stops the render:
--- a lifted preset or user colour is logged with `report`, and a derived
--- colour is lifted with no message.

local loader = dofile((debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './') .. 'loader.lua')
local colour = loader.vendor('colour')
local presets = loader.common('presets')

local M = {}

--- @alias KitSource { preset: string } | { base: { paper: string, ink: string, accent: string, hues: table<string,string>|nil } }

--- @class KitLift
--- @field token string Token that was lifted.
--- @field against string Background token with the lowest ratio before the lift.
--- @field from string Colour before the lift.
--- @field to string Colour after the lift.
--- @field ratio number Lowest ratio before the lift.
--- @field reached number Lowest ratio after the lift, under the goal when no mix reaches it.
--- @field goal number Ratio that the lift aims for.
--- @field scheme string `light` or `dark`.

--- @type number Contrast goal of text, WCAG 2.2 criterion 1.4.3.
M.GOAL = 4.5

--- @type string[] Callout hues, in output order.
M.HUES = { 'note', 'tip', 'warning', 'important', 'caution' }

--- @type string[] Every token, in output order.
M.TOKENS = {
  'paper', 'ink', 'muted', 'tint', 'card', 'line',
  'accent', 'accent-high', 'accent-low', 'accent-text', 'link', 'on-accent',
  'ground-1', 'ground-2', 'on-ground-accent', 'on-ground-text', 'on-ground-title',
  'chrome', 'chrome-fg', 'chrome-accent', 'code-bg', 'code-ink',
  'note', 'tip', 'warning', 'important', 'caution',
  'note-text', 'tip-text', 'warning-text', 'important-text', 'caution-text',
}

--- @type table<string, string[]> Backgrounds that each text token is lifted against.
M.PAIRS = {
  ink = { 'paper', 'tint', 'card' },
  muted = { 'paper', 'tint', 'card' },
  ['accent-text'] = { 'paper', 'tint', 'card' },
  link = { 'paper', 'tint', 'card' },
  ['on-accent'] = { 'accent' },
  ['on-ground-accent'] = { 'ground-1', 'ground-2' },
  ['on-ground-text'] = { 'ground-1', 'ground-2' },
  ['on-ground-title'] = { 'ground-1', 'ground-2' },
  ['chrome-fg'] = { 'chrome' },
  ['chrome-accent'] = { 'chrome' },
  ['code-ink'] = { 'code-bg' },
  ['note-text'] = { 'paper', 'tint' },
  ['tip-text'] = { 'paper', 'tint' },
  ['warning-text'] = { 'paper', 'tint' },
  ['important-text'] = { 'paper', 'tint' },
  ['caution-text'] = { 'paper', 'tint' },
}

--- @type string[] Lifted tokens, in the order of the report.
local LIFT_ORDER = {
  'ink', 'muted', 'accent-text', 'link', 'on-accent',
  'on-ground-title', 'on-ground-text', 'on-ground-accent',
  'chrome-fg', 'chrome-accent', 'code-ink',
  'note-text', 'tip-text', 'warning-text', 'important-text', 'caution-text',
}

--- @type table<string, string> Callout hues of a base source that gives none.
local DEFAULT_HUES = {
  note = '#0d6efd',
  tip = '#198754',
  warning = '#ffc107',
  important = '#dc3545',
  caution = '#fd7e14',
}

--- @type string[] Tokens that a base source must give.
local BASE_TOKENS = { 'paper', 'ink', 'accent' }

local BLACK = '#000000'
local WHITE = '#ffffff'

--- @type table<string, boolean>
local KNOWN = {}
for _, token in ipairs(M.TOKENS) do
  KNOWN[token] = true
end

--- Round half up, as a browser rounds a channel.
--- @param x number
--- @return integer
local function round(x)
  return math.floor(x + 0.5 + 1e-11)
end

--- Answer the channels of a six-digit hex colour.
--- @param hex string
--- @return number, number, number
local function channels(hex)
  return tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)
end

--- Mix two colours, `weight` of the first and the rest of the second, as Sass `mix()` does for opaque colours.
--- @param first string Hex colour
--- @param second string Hex colour
--- @param weight number From 0 to 1
--- @return string Hex colour, with whole channels
function M.mix(first, second, weight)
  local r1, g1, b1 = channels(first)
  local r2, g2, b2 = channels(second)
  return string.format('#%02x%02x%02x',
    round(r1 * weight + r2 * (1 - weight)),
    round(g1 * weight + g2 * (1 - weight)),
    round(b1 * weight + b2 * (1 - weight)))
end

--- Answer the WCAG contrast ratio of two hex colours.
--- @param first string
--- @param second string
--- @return number
function M.ratio(first, second)
  return colour.contrast_ratio(first, second)
end

--- Answer whether a colour is light, as Quarto `tone()` decides: it has less
--- than 3.1:1 on white and more contrast on black than on white.
--- @param hex string
--- @return boolean
function M.is_light(hex)
  local on_white = M.ratio(hex, WHITE)
  return on_white < 3.1 and M.ratio(hex, BLACK) > on_white
end

--- Read a CSS colour as a lower case six-digit hex value.
--- @param value string Hex with three or six digits, a CSS colour name, `rgb()` or `hsl()`
--- @return string|nil Hex colour, or nil when the value is not a colour that this module reads
function M.hex(value)
  if type(value) ~= 'string' then
    return nil
  end
  local text = value:lower():gsub('%s', '')
  if text:match('^#%x%x%x$') or text:match('^#%x%x%x%x%x%x$') then
    return colour.expand_hex_colour(text)
  end
  if colour.is_named_colour(text) then
    return colour.named_to_HTML(text):lower()
  end
  if text:match('^rgb%(%d+,%d+,%d+%)$') then
    return colour.RGB_to_HTML(text):lower()
  end
  if text:match('^hsl%(') then
    local ok, hex = pcall(colour.HSL_to_HTML, text)
    if ok and type(hex) == 'string' and hex:match('^#%x%x%x%x%x%x$') then
      return hex:lower()
    end
  end
  return nil
end

--- Answer which of two candidates has more contrast on a fill.
--- @param fill string
--- @param first string
--- @param second string
--- @return string
local function better_on(fill, first, second)
  return M.ratio(first, fill) >= M.ratio(second, fill) and first or second
end

--- Answer the lowest ratio of a colour on a list of backgrounds, and that background.
--- @param fg string
--- @param backgrounds string[]
--- @return number ratio
--- @return integer index
local function weakest(fg, backgrounds)
  local lowest, index = math.huge, 1
  for i, bg in ipairs(backgrounds) do
    local ratio = M.ratio(fg, bg)
    if ratio < lowest then
      lowest, index = ratio, i
    end
  end
  return lowest, index
end

--- Lift a foreground until it reaches the goal on every background: mix it
--- towards black on a light first background, or towards white on a dark one,
--- then the other way when that direction does not reach the goal.
--- @param fg string Hex colour
--- @param backgrounds string[] Hex colours
--- @param goal number
--- @return string Hex colour, the mix with the highest lowest ratio when none reaches the goal
--- @return number Lowest ratio of that colour on the backgrounds
function M.lift(fg, backgrounds, goal)
  local targets = M.is_light(backgrounds[1]) and { BLACK, WHITE } or { WHITE, BLACK }
  local best, reached = fg, 0
  for _, target in ipairs(targets) do
    for step = 0, 100 do
      local candidate = M.mix(target, fg, step / 100)
      local ratio = weakest(candidate, backgrounds)
      if ratio >= goal then
        return candidate, ratio
      end
      if ratio > reached then
        best, reached = candidate, ratio
      end
    end
  end
  return best, reached
end

--- @type { [1]: string, [2]: fun(t: table<string, string>, hues: table<string, string>): string }[]
--- How each token is derived when the source leaves it out, in dependency order.
local DERIVE = {
  { 'tint', function(t) return M.mix(t.paper, t.ink, 0.96) end },
  { 'card', function(t) return M.mix(t.paper, t.ink, 0.95) end },
  { 'line', function(t) return M.mix(t.ink, t.paper, 0.14) end },
  { 'muted', function(t) return M.mix(t.ink, t.paper, 0.65) end },
  { 'accent-high', function(t) return M.mix(t.accent, WHITE, 0.6) end },
  { 'accent-low', function(t) return M.mix(t.accent, BLACK, 0.6) end },
  { 'accent-text', function(t) return t.accent end },
  { 'link', function(t) return t['accent-text'] end },
  { 'on-accent', function(t) return better_on(t.accent, t.paper, t.ink) end },
  { 'chrome', function(t) return M.mix(t.paper, t.ink, 0.94) end },
  { 'chrome-fg', function(t) return better_on(t.chrome, t.paper, t.ink) end },
  { 'chrome-accent', function(t) return t.accent end },
  { 'ground-1', function(t) return t.chrome end },
  { 'ground-2', function(t) return M.mix(t['ground-1'], t.accent, 0.8) end },
  { 'on-ground-title', function(t) return better_on(t['ground-1'], t.paper, t.ink) end },
  { 'on-ground-text', function(t) return M.mix(t['on-ground-title'], t['ground-1'], 0.85) end },
  { 'on-ground-accent', function(t) return t['accent-high'] end },
  { 'code-bg', function(t) return t.tint end },
  { 'code-ink', function(t) return t.ink end },
  { 'note', function(_, hues) return hues.note end },
  { 'tip', function(_, hues) return hues.tip end },
  { 'warning', function(_, hues) return hues.warning end },
  { 'important', function(_, hues) return hues.important end },
  { 'caution', function(_, hues) return hues.caution end },
  { 'note-text', function(t) return M.mix(t.note, t.ink, 0.62) end },
  { 'tip-text', function(t) return M.mix(t.tip, t.ink, 0.62) end },
  { 'warning-text', function(t) return M.mix(t.warning, t.ink, 0.62) end },
  { 'important-text', function(t) return M.mix(t.important, t.ink, 0.62) end },
  { 'caution-text', function(t) return M.mix(t.caution, t.ink, 0.62) end },
}

--- Read a colour of the source or of the user, or stop.
--- @param value any
--- @param token string
--- @param where string Origin of the value, for the message
--- @param ctx KitContext
--- @return string
local function read_colour(value, token, where, ctx)
  local hex = M.hex(value)
  if hex == nil then
    ctx.stop(string.format(
      'cannot read the colour "%s" of the token "%s" (%s); use a hex value, rgb(), hsl() or a CSS colour name.',
      tostring(value), token, where))
  end
  return hex
end

--- Answer the colours that the source gives for one scheme.
--- @param source KitSource
--- @param scheme 'light'|'dark'
--- @param ctx KitContext
--- @return table<string, string> given Colours by token
--- @return table<string, string> hues Callout hues for derivation
local function source_colours(source, scheme, ctx)
  local given, raw, hues = {}, nil, {}
  if type(source) == 'table' and source.preset ~= nil then
    local data = presets.read(source.preset, ctx)
    raw = data.scheme == 'dark' and data.dark or data[scheme]
    if type(raw) ~= 'table' then
      ctx.stop(string.format('the preset "%s" has no %s scheme.', source.preset, scheme))
    end
    for token, value in pairs(raw) do
      if not KNOWN[token] then
        ctx.stop(string.format('the preset "%s" sets the unknown token "%s" in its %s scheme.',
          source.preset, token, scheme))
      end
      given[token] = read_colour(value, token, 'preset ' .. source.preset .. ', ' .. scheme, ctx)
    end
  elseif type(source) == 'table' and type(source.base) == 'table' then
    for _, token in ipairs(BASE_TOKENS) do
      if source.base[token] ~= nil then
        given[token] = read_colour(source.base[token], token, 'base colours, ' .. scheme, ctx)
      end
    end
    for name, value in pairs(source.base.hues or {}) do
      if DEFAULT_HUES[name] == nil then
        ctx.stop(string.format('unknown callout hue "%s"; use one of %s.', name, table.concat(M.HUES, ', ')))
      end
      hues[name] = read_colour(value, name, 'base hues, ' .. scheme, ctx)
    end
  else
    ctx.stop('palette.resolve: give the source as { preset = name } or { base = { paper, ink, accent } }.')
  end
  for name, value in pairs(DEFAULT_HUES) do
    hues[name] = hues[name] or value
  end
  return given, hues
end

--- Resolve every token of one scheme, derive missing tokens, lift failing pairs to the goal.
--- @param source KitSource
--- @param scheme 'light'|'dark'
--- @param overrides table<string,string>|nil User colours by token name.
--- @param settings { goal: number|nil }|nil Default goal 4.5.
--- @param ctx KitContext
--- @return table<string,string> tokens Hex colours by token name.
--- @return KitLift[] lifted Preset and user colours that were lifted, in report order.
function M.resolve(source, scheme, overrides, settings, ctx)
  if scheme ~= 'light' and scheme ~= 'dark' then
    ctx.stop(string.format('the colour scheme must be light or dark, but was "%s".', tostring(scheme)))
  end
  local goal = (settings and tonumber(settings.goal)) or M.GOAL
  local tokens, hues = source_colours(source, scheme, ctx)
  local explicit = {}
  for token in pairs(tokens) do
    explicit[token] = true
  end

  local unknown = {}
  for token, value in pairs(overrides or {}) do
    if KNOWN[token] then
      tokens[token] = read_colour(value, token, 'user colour, ' .. scheme, ctx)
      explicit[token] = true
    else
      unknown[#unknown + 1] = token
    end
  end
  if #unknown > 0 then
    table.sort(unknown)
    ctx.stop(string.format('unknown colour token %s; use one of %s.',
      '"' .. table.concat(unknown, '", "') .. '"', table.concat(M.TOKENS, ', ')))
  end

  local missing = {}
  for _, token in ipairs(BASE_TOKENS) do
    if tokens[token] == nil then
      missing[#missing + 1] = token
    end
  end
  if #missing > 0 then
    ctx.stop(string.format('the %s scheme has no %s colour; the palette needs paper, ink and accent.',
      scheme, table.concat(missing, ', ')))
  end

  for _, rule in ipairs(DERIVE) do
    local token, derive = rule[1], rule[2]
    if tokens[token] == nil then
      tokens[token] = derive(tokens, hues)
    end
  end

  local lifted = {}
  for _, token in ipairs(LIFT_ORDER) do
    local names = M.PAIRS[token]
    local backgrounds = {}
    for i, name in ipairs(names) do
      backgrounds[i] = tokens[name]
    end
    local ratio, index = weakest(tokens[token], backgrounds)
    if ratio < goal then
      local to, reached = M.lift(tokens[token], backgrounds, goal)
      if explicit[token] then
        lifted[#lifted + 1] = {
          token = token, against = names[index], from = tokens[token], to = to,
          ratio = ratio, reached = reached, goal = goal, scheme = scheme,
        }
      end
      tokens[token] = to
    end
  end
  return tokens, lifted
end

--- Write one warning per lifted pair: token, background, old and new colour, old ratio,
--- and the ratio reached when it is under the goal.
--- @param lifted KitLift[]
--- @param ctx KitContext
function M.report(lifted, ctx)
  for _, lift in ipairs(lifted) do
    local outcome = 'it is lifted to ' .. lift.to .. '. Set a colour with more contrast to keep your own.'
    if lift.reached < lift.goal then
      outcome = string.format('no mix with black or white reaches it on every background, so %s is used, with %.2f:1. '
        .. 'Set backgrounds that are closer to each other.', lift.to, lift.reached)
    end
    ctx.warn(string.format('the colour %s of "%s" has %.2f:1 on "%s" in the %s scheme, under %.1f:1; %s',
      lift.from, lift.token, lift.ratio, lift.against, lift.scheme, lift.goal, outcome))
  end
end

--- Answer the declarations of one scheme, on one line.
--- @param tokens table<string, string>
--- @return string
local function declarations(tokens)
  local parts = {}
  for _, token in ipairs(M.TOKENS) do
    if tokens[token] ~= nil then
      parts[#parts + 1] = '--kit-' .. token .. ': ' .. tokens[token] .. ';'
    end
  end
  return table.concat(parts, ' ')
end

--- CSS with `--kit-*` for both schemes.
--- @param light table<string, string> Tokens of the first rule.
--- @param dark table<string, string>|nil Tokens of the second rule, or nil for one rule.
--- @param selectors { light: string|nil, dark: string|nil }|nil Default `:root` and `body.quarto-dark`; the deck uses `:root:root`.
--- @return string CSS, one rule per line
function M.css(light, dark, selectors)
  selectors = selectors or {}
  local lines = { (selectors.light or ':root') .. ' { ' .. declarations(light) .. ' }' }
  if dark ~= nil then
    lines[2] = (selectors.dark or 'body.quarto-dark') .. ' { ' .. declarations(dark) .. ' }'
  end
  return table.concat(lines, '\n')
end

--- Hold each highlighting style at the goal on every code background.
--- @param style { color: string|nil, bold: boolean|nil, italic: boolean|nil, underline: boolean|nil } Token style of a highlighting theme.
--- @param backgrounds string[] Code backgrounds of one tone, as hex colours.
--- @return { colour: string, bold: boolean, italic: boolean, underline: boolean }|nil Style, or nil when the style has no colour that this module reads.
function M.held_style(style, backgrounds)
  local hex = M.hex(style and style.color)
  if hex == nil then
    return nil
  end
  local painted = {}
  for i, bg in ipairs(backgrounds) do
    painted[i] = assert(M.hex(bg), 'palette.held_style: the code background "' .. tostring(bg) .. '" is not a colour.')
  end
  if weakest(hex, painted) < M.GOAL then
    hex = M.lift(hex, painted, M.GOAL)
  end
  return {
    colour = hex,
    bold = style.bold == true,
    italic = style.italic == true,
    underline = style.underline == true,
  }
end

return M
