--- Atelier - Palette
--- @module "palette"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief The resolved Atelier colour tokens for one preset and one scheme.
--- @description The common resolver `_vendor/quarto-kit/palette.lua` gives the `kit`
--- tokens of each scheme: from `_vendor/quarto-kit/<name>.yml` for the `quarto`
--- and `terminal` presets, and from the brand base colours for the `default`
--- preset. This module answers them, and the Atelier tokens that the common
--- set has no name for. `M.KIT_NAMES` lists the Atelier tokens that take a
--- `kit` token; `html/theme.scss` maps the same pairs to `var(--kit-*)`.
---
--- Quarto compiles the Atelier SCSS for HTML only, so the formats without
--- Sass read the other tokens from this module. It ports the colour functions
--- of `html/chrome.scss`, the dark page fallback of `html/dark.scss`, and the
--- token chain of `html/chrome.scss`, `html/theme.scss` and
--- `html/content.scss`. A change to one of these files needs the same change
--- here. `html/presets.scss` repeats the preset colours for the Bootstrap
--- colours that Sass bakes in; a unit test compares it with the preset files.
---
--- A brand sets Sass variables in `defaults.bootstrap.defaults`. This module
--- reads these ones, and ignores the other `atelier-*` variables:
--- `atelier-preset`, `atelier-chrome`, `atelier-chrome-bg`, `atelier-chrome-fg`,
--- `atelier-chrome-muted`, `atelier-chrome-accent`,
--- `atelier-chrome-accent-soft-alpha`, `atelier-chrome-light-{bg,fg,accent}`,
--- `atelier-chrome-dark-{bg,fg,accent}`, `atelier-terminal-*` (colours),
--- `atelier-terminal-decoration`, `atelier-code-ink`, `atelier-text-muted`,
--- and the Bootstrap `body-bg`, `body-color`, `primary`, `secondary`,
--- `link-color`, `headings-color`, `blue`, `green`, `yellow`, `orange`, `red`.
--- A value that names a brand colour alone, such as `$dark` or `$brand-orange`,
--- takes the colour of that brand colour in the scheme.

local EXTENSION_NAME = 'atelier'

local HERE = debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './'

local loader = dofile(HERE .. '_vendor/quarto-kit/loader.lua')
local colour_mod = loader.vendor('colour')
local kit = loader.common('palette')
local presets = loader.common('presets')

--- @type KitContext
local ctx = loader.common('context').new({ name = EXTENSION_NAME })

local M = {}

--- A colour: red, green and blue from 0 to 255, which can be fractional as
--- in Dart Sass, and alpha from 0 to 1.
--- @alias Colour { r: number, g: number, b: number, a: number }

local BLACK = { r = 0, g = 0, b = 0, a = 1 }
local WHITE = { r = 255, g = 255, b = 255, a = 1 }

--- @type number Contrast of the muted and accent text of the chrome, as `$_atelier-chrome-text-ratio` of `html/chrome.scss`.
local CHROME_TEXT_RATIO = 4.6

--- @type number Contrast of the accent ink on its soft fill, as `$_atelier-accent-ink-ratio` of `html/chrome.scss`.
local ACCENT_INK_RATIO = 4.6

--- Build a colour from a hex string such as `#1b242e`, `#fff` or `#1b242e80`.
--- @param hex string
--- @return Colour|nil
local function from_hex(hex)
  local digits = hex:match('^#(%x+)$')
  if digits == nil then
    return nil
  end
  if #digits == 3 or #digits == 4 then
    digits = digits:gsub('.', '%0%0')
  end
  if #digits ~= 6 and #digits ~= 8 then
    return nil
  end
  local alpha = #digits == 8 and tonumber(digits:sub(7, 8), 16) / 255 or 1
  return {
    r = tonumber(digits:sub(1, 2), 16),
    g = tonumber(digits:sub(3, 4), 16),
    b = tonumber(digits:sub(5, 6), 16),
    a = alpha,
  }
end

--- Read one `rgb()` channel or the alpha: a number, or a percentage of `full`.
--- @param text string
--- @param full number The value of 100%
--- @return number|nil
local function channel(text, full)
  local number, percent = text:match('^([%d.]+)(%%?)$')
  if number == nil or tonumber(number) == nil then
    return nil
  end
  if percent == '%' then
    return tonumber(number) / 100 * full
  end
  return tonumber(number)
end

--- Build a colour from the arguments of `rgb()` or `rgba()`, with commas
--- (`16, 18, 22, 0.5`) or with spaces and a slash (`16 18 22 / 50%`).
--- @param arguments string
--- @return Colour|nil
local function from_rgb_arguments(arguments)
  local parts = {}
  for part in arguments:gsub('/', ' '):gsub(',', ' '):gmatch('%S+') do
    table.insert(parts, part)
  end
  if #parts ~= 3 and #parts ~= 4 then
    return nil
  end
  local r, g, b = channel(parts[1], 255), channel(parts[2], 255), channel(parts[3], 255)
  local a = parts[4] and channel(parts[4], 1) or 1
  if r == nil or g == nil or b == nil or a == nil then
    return nil
  end
  return { r = r, g = g, b = b, a = a }
end

--- Parse a CSS colour: hex, a named colour, `rgb()`, `rgba()`, `hsl()` or `hwb()`.
--- @param value any A string, or a value that is not a colour
--- @return Colour|nil The colour, or nil when the value is not a colour
function M.parse(value)
  if type(value) == 'table' and value.r ~= nil then
    return value
  end
  if type(value) ~= 'string' then
    return nil
  end
  local text = value:lower():gsub('^%s+', ''):gsub('%s+$', '')
  if text:match('^#') then
    return from_hex(text)
  end
  if colour_mod.is_named_colour(text) then
    return from_hex(colour_mod.named_to_HTML(text):lower())
  end
  local arguments = text:match('^rgba?%((.*)%)$')
  if arguments ~= nil then
    return from_rgb_arguments(arguments)
  end
  local converters = { hsl = colour_mod.HSL_to_HTML, hwb = colour_mod.HWB_to_HTML }
  local kind = text:match('^(%a+)%(')
  if converters[kind] then
    local ok, hex = pcall(converters[kind], text)
    if ok and hex then
      return from_hex(hex:lower())
    end
  end
  return nil
end

--- Round half up, as Sass `math.round()` does, with the Sass tolerance for
--- a value that sits a rounding error under the half.
--- @param x number
--- @return integer
local function round(x)
  return math.floor(x + 0.5 + 1e-11)
end

--- The colour with each channel rounded to a whole number, as the browser
--- paints it (`atelier-rendered()`).
--- @param c Colour
--- @return Colour
local function rendered(c)
  return { r = round(c.r), g = round(c.g), b = round(c.b), a = c.a }
end

--- The colour with another alpha (Sass `rgba($color, $alpha)`).
--- @param c Colour
--- @param alpha number
--- @return Colour
local function with_alpha(c, alpha)
  return { r = c.r, g = c.g, b = c.b, a = alpha }
end

--- Sass `mix()`: $weight of $c1 and the rest of $c2, with the alpha of each
--- weighting the channels, as Dart Sass does for legacy colours.
--- @param c1 Colour
--- @param c2 Colour
--- @param weight number From 0 to 1
--- @return Colour
function M.mix(c1, c2, weight)
  local scaled = weight * 2 - 1
  local alpha_delta = c1.a - c2.a
  local combined
  if scaled * alpha_delta == -1 then
    combined = scaled
  else
    combined = (scaled + alpha_delta) / (1 + scaled * alpha_delta)
  end
  local w1 = (combined + 1) / 2
  local w2 = 1 - w1
  return {
    r = c1.r * w1 + c2.r * w2,
    g = c1.g * w1 + c2.g * w2,
    b = c1.b * w1 + c2.b * w2,
    a = c1.a * weight + c2.a * (1 - weight),
  }
end

local function mix_rendered(c1, c2, weight)
  return rendered(M.mix(c1, c2, weight))
end

--- The WCAG relative luminance, as `atelier-luminance()` computes it.
--- @param c Colour
--- @return number
local function luminance(c)
  local function linear(channel)
    local value = channel / 255
    if value < 0.03928 then
      return value / 12.92
    end
    return ((value + 0.055) / 1.055) ^ 2.4
  end
  return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
end

--- The WCAG contrast ratio of two colours, as `atelier-ratio()` computes it.
--- @param a Colour
--- @param b Colour
--- @return number
function M.ratio(a, b)
  local la = luminance(a) + 0.05
  local lb = luminance(b) + 0.05
  return math.max(la, lb) / math.min(la, lb)
end

--- Quarto's `tone()`: `light` or `dark`.
--- @param c Colour
--- @return string
function M.tone(c)
  local with_white = M.ratio(c, WHITE)
  local with_black = M.ratio(c, BLACK)
  if with_white < 3.1 and with_black > with_white then
    return 'light'
  end
  return 'dark'
end

--- Quarto's `theme-contrast()` at a goal ratio: mix towards black on a light
--- background, or white on a dark one, one percent at a time.
local function theme_contrast(c, bg, goal)
  local mix_with = M.tone(bg) == 'light' and BLACK or WHITE
  local percent = 100
  local ratio = 0
  local result = nil
  while ratio < goal and percent > 0 do
    result = M.mix(c, mix_with, percent / 100)
    ratio = M.ratio(result, bg)
    percent = percent - 1
  end
  return result
end

local function toward(bg)
  return M.tone(bg) == 'light' and BLACK or WHITE
end

local function contrast_on_tint(c, bg, alpha, goal)
  local target = toward(bg)
  for step = 0, 100 do
    local candidate = mix_rendered(target, c, step / 100)
    if M.ratio(candidate, mix_rendered(candidate, bg, alpha)) >= (goal or 4.5) then
      return candidate
    end
  end
  return target
end

local function contrast_all(c, bgs, goal)
  local target = toward(bgs[1])
  local painted = {}
  for index, bg in ipairs(bgs) do
    painted[index] = rendered(bg)
  end
  for step = 0, 100 do
    local candidate = mix_rendered(target, c, step / 100)
    local passes = true
    for _, bg in ipairs(painted) do
      if M.ratio(candidate, bg) < goal then
        passes = false
      end
    end
    if passes then
      return candidate
    end
  end
  return target
end

local function contrast(c, bg, goal)
  return contrast_all(c, { bg }, goal)
end

--- The colour as `#rrggbb`, painted on a background when it is translucent.
--- @param c Colour
--- @param bg Colour The background under a translucent colour
--- @return string
function M.hex(c, bg)
  local painted = c
  if c.a < 1 then
    painted = M.mix({ r = c.r, g = c.g, b = c.b, a = 1 }, bg, c.a)
  end
  painted = rendered(painted)
  return string.format('#%02x%02x%02x', painted.r, painted.g, painted.b)
end

--- The colour as CSS: `#rrggbb` when opaque, `rgba()` when translucent, with
--- whole channels, as the browser paints it.
--- @param c Colour
--- @return string
function M.css(c)
  local painted = rendered(c)
  if c.a >= 1 then
    return string.format('#%02x%02x%02x', painted.r, painted.g, painted.b)
  end
  local alpha = (string.format('%.3f', c.a):gsub('%.?0+$', ''))
  if alpha == '' then
    alpha = '0'
  end
  return string.format('rgba(%d, %d, %d, %s)', painted.r, painted.g, painted.b, alpha)
end

local function atelier_theme_contrast(c, bg, goal)
  return contrast(theme_contrast(c, bg, 4.5), bg, goal or 4.5)
end

local function on(fill, bg, fg, goal)
  local start = M.ratio(fg, fill) > M.ratio(bg, fill) and fg or bg
  local target = M.ratio(WHITE, fill) > M.ratio(BLACK, fill) and WHITE or BLACK
  local painted = rendered(fill)
  for step = 0, 100 do
    local candidate = mix_rendered(target, start, step / 100)
    if M.ratio(candidate, painted) >= goal then
      return candidate
    end
  end
  return target
end

local function hue_border(hue, bg)
  return contrast(M.mix(hue, bg, 0.6), bg, 3)
end

local function hue_ink(hue, fg, bg)
  return contrast(M.mix(hue, fg, 0.62), bg, 4.5)
end

--- The presets that `html/presets.scss` accepts. `quarto` and `terminal`
--- read their colours from `_vendor/quarto-kit/<name>.yml`.
--- @type table<string, boolean>
local PRESETS = { default = true, quarto = true, terminal = true }

--- The Atelier tokens that a `kit` token gives, by Atelier name.
--- `html/theme.scss` maps the same pairs to `var(--kit-*)`.
--- @type table<string, string>
M.KIT_NAMES = {
  bg = 'paper',
  fg = 'ink',
  surface = 'tint',
  border = 'line',
  muted = 'muted',
  ['accent-text'] = 'accent-text',
  link = 'link',
  ['code-ink'] = 'code-ink',
  ['navbar-bg'] = 'chrome',
  ['navbar-fg'] = 'chrome-fg',
}

--- The Sass variable that each `kit` token of a preset sets, as
--- `html/presets.scss` sets it.
--- @type table<string, string>
M.PRESET_VARIABLES = {
  paper = 'body-bg',
  ink = 'body-color',
  accent = 'primary',
  link = 'link-color',
  muted = 'atelier-text-muted',
  ['code-ink'] = 'atelier-code-ink',
  chrome = 'atelier-chrome-bg',
  ['chrome-fg'] = 'atelier-chrome-fg',
  note = 'blue',
  tip = 'green',
  warning = 'yellow',
  important = 'red',
  caution = 'orange',
}

--- The other Sass variables that a preset takes from its `kit` tokens, as
--- `html/presets.scss` sets them. Both presets pin a dark chrome, so the
--- chrome accent of the preset is the source that `html/chrome.scss` holds
--- at 4.6:1 on the tinted chrome surfaces.
--- @type table<string, table<string, string>>
M.PRESET_EXTRA = {
  quarto = { ['atelier-chrome-dark-accent'] = 'chrome-accent' },
  terminal = {
    ['atelier-chrome-dark-accent'] = 'chrome-accent',
    ['atelier-terminal-bg'] = 'tint',
    ['atelier-terminal-prompt'] = 'accent-text',
  },
}

--- The chrome accent tint of a preset, `$atelier-chrome-accent-soft-alpha`
--- as `html/presets.scss` sets it. A preset with none takes the 0.16 of
--- `html/chrome.scss`.
--- @type table<string, number>
M.PRESET_SOFT_ALPHA = { quarto = 0.12 }

--- The brand Sass variable of each `kit` token that a user can set.
--- @type table<string, string>
local USER_COLOURS = { paper = 'body-bg', ink = 'body-color', accent = 'primary', link = 'link-color' }

local ATELIER_DARK = { bg = '#1b242e', fg = '#e8edf2', accent = '#7fa8c4' }

--- The Bootstrap colours that colour the callouts, and their defaults.
--- @type table<integer, { name: string, callout: string, default: string }>
local CALLOUT_HUES = {
  { name = 'blue', callout = 'note', default = '#0d6efd' },
  { name = 'green', callout = 'tip', default = '#198754' },
  { name = 'yellow', callout = 'warning', default = '#ffc107' },
  { name = 'orange', callout = 'caution', default = '#fd7e14' },
  { name = 'red', callout = 'important', default = '#dc3545' },
}

--- Answer the name of the Sass variable that a value names alone, as `dark`
--- for `$dark`, or nil for any other value.
--- @param value any
--- @return string|nil
local function colour_reference(value)
  return type(value) == 'string' and value:match('^%s*%$([%w_-]+)%s*$') or nil
end

--- The brand values that `colour()` has warned about, so that each warns once.
--- @type table<string, boolean>
local warned = {}

--- A set of Sass variables, with `!default` semantics: a variable that holds
--- a value keeps it. Brand Bootstrap defaults can hold a value that is not a
--- colour, such as a Sass expression; `colour()` warns once and ignores it.
--- @param initial table<string, any>
--- @return table
local function variables(initial)
  local values = {}
  for name, value in pairs(initial) do
    values[name] = value
  end
  local env = {}
  function env.get(name)
    return values[name]
  end
  function env.set(name, value)
    values[name] = value
  end
  function env.default(name, value)
    if values[name] == nil then
      values[name] = value
    end
  end
  function env.colour(name)
    local value = values[name]
    if value == nil then
      return nil
    end
    local parsed = M.parse(value)
    if parsed == nil then
      local key = name .. '=' .. tostring(value)
      if not warned[key] then
        warned[key] = true
        local reference = colour_reference(value)
        if reference then
          local palette_name = reference:match('^brand%-(.+)$')
          local kind = palette_name and 'palette colour' or 'brand colour'
          local section = palette_name and '`color.palette`' or '`color`'
          ctx.warn(
            'the brand value of "' .. name .. '" is "' .. value .. '", but the brand has no ' .. kind ..
            ' named "' .. (palette_name or reference) .. '" in this scheme. The colour tokens ignore it, and ' ..
            'these tokens set the chrome, page and link colours in every format. Add "' ..
            (palette_name or reference) .. '" under ' .. section .. ' in the brand, or use a hex, rgb() or ' ..
            'named colour.'
          )
        else
          ctx.warn(
            'the brand value of "' .. name .. '" is not a colour that Atelier can read outside Sass: "' ..
            tostring(value) .. '". The colour tokens ignore it, and these tokens set the chrome, page and ' ..
            'link colours in every format. Use a hex, rgb() or named colour, or a brand colour such as ' ..
            '$primary, $dark or $brand-<name>.'
          )
        end
      end
      values[name] = nil
      return nil
    end
    values[name] = parsed
    return parsed
  end
  function env.number(name)
    return tonumber(values[name])
  end
  return env
end

--- Set the Sass variables of a preset from its `kit` tokens, as
--- `html/presets.scss` sets them.
--- @param v table The variables
--- @param preset string
--- @param tokens table<string, string> The `kit` tokens of the preset
local function apply_kit(v, preset, tokens)
  for token, name in pairs(M.PRESET_VARIABLES) do
    v.set(name, M.parse(tokens[token]))
  end
  for name, token in pairs(M.PRESET_EXTRA[preset] or {}) do
    v.default(name, M.parse(tokens[token]))
  end
  v.default('atelier-chrome', 'dark')
  v.default('atelier-chrome-accent-soft-alpha', M.PRESET_SOFT_ALPHA[preset])
end

--- Apply the dark page fallback of `html/dark.scss`.
--- @param v table The variables
local function apply_dark_fallback(v)
  local bg = v.colour('body-bg')
  if bg ~= nil and M.tone(bg) ~= 'light' then
    return
  end
  local dark_bg = M.parse(ATELIER_DARK.bg)
  v.set('body-bg', dark_bg)
  v.set('body-color', M.parse(ATELIER_DARK.fg))
  local primary = v.colour('primary')
  if primary == nil then
    v.set('primary', M.parse(ATELIER_DARK.accent))
  else
    v.set('primary', atelier_theme_contrast(primary, dark_bg))
  end
  local link = v.colour('link-color')
  if link ~= nil then
    v.set('link-color', atelier_theme_contrast(link, dark_bg))
  end
end

--- Whether the brand value of `atelier-terminal-decoration` leaves the terminal
--- decoration on: only `false` and `'false'` turn it off.
--- @param value any The brand value, or nil
--- @return boolean
local function decoration_on(value)
  return value ~= false and value ~= 'false'
end

--- Resolve the tokens from a set of inputs. This function does not read the
--- document, so a test can call it with any inputs.
--- @param inputs { scheme: string, preset: string|nil, variables: table<string, any>, kit: table<string, string>|nil }
---   `variables` holds the Sass variables that the brand sets: its theme
---   colours (`body-bg`, `body-color`, `primary`, `secondary`, ...), its
---   palette as `brand-<name>`, and its Bootstrap defaults. `kit` holds the
---   `kit` tokens of the scheme, which give the tokens of `M.KIT_NAMES`, and
---   the preset variables of a preset other than `default`.
--- @return table<string, Colour> tokens
--- @return { accent: Colour, hues: table<string, Colour> } base The page accent and the callout hues
function M.resolve(inputs)
  local scheme = inputs.scheme
  if scheme ~= 'light' and scheme ~= 'dark' then
    ctx.stop('palette: the scheme must be light or dark, but was "' .. tostring(scheme) .. '".')
  end
  local v = variables(inputs.variables or {})
  local preset = inputs.preset or v.get('atelier-preset') or 'default'
  if not PRESETS[preset] then
    ctx.stop('atelier-preset must be default, quarto, or terminal, but was ' .. tostring(preset) .. '.')
  end

  local brand_primary = v.get('primary') ~= nil
  if inputs.kit ~= nil and preset ~= 'default' then
    apply_kit(v, preset, inputs.kit)
  end
  if scheme == 'dark' then
    apply_dark_fallback(v)
  end

  for _, hue in ipairs(CALLOUT_HUES) do
    if v.get('brand-' .. hue.name) ~= nil then
      v.default(hue.name, v.colour('brand-' .. hue.name))
    end
  end

  local chrome = v.get('atelier-chrome') or 'auto'
  if chrome ~= 'auto' and chrome ~= 'light' and chrome ~= 'dark' then
    ctx.stop('$atelier-chrome must be auto, light, or dark, but was ' .. tostring(chrome) .. '.')
  end
  v.default('atelier-chrome-dark-bg', ATELIER_DARK.bg)
  v.default('atelier-chrome-dark-fg', ATELIER_DARK.fg)
  v.default('atelier-chrome-dark-accent', ATELIER_DARK.accent)
  v.default('atelier-chrome-light-bg', '#eef1f5')
  v.default('atelier-chrome-light-fg', '#1b242e')
  v.default('atelier-chrome-light-accent', '#1f5f80')

  local page_bg = v.colour('body-bg') or M.parse('#fff')
  local page_fg = v.colour('body-color') or M.parse('#212529')
  local page_accent = v.colour('primary') or M.parse('#0d6efd')
  local pinned = nil
  if chrome ~= 'auto' then
    pinned = {}
    for _, part in ipairs({ 'bg', 'fg', 'accent' }) do
      pinned[part] = v.colour('atelier-chrome-' .. chrome .. '-' .. part)
    end
  end

  local t = {}

  local chrome_bg_source = pinned and pinned.bg or mix_rendered(page_bg, page_fg, 0.94)
  t['navbar-bg'] = v.colour('atelier-chrome-bg') or chrome_bg_source
  local chrome_fg_source = pinned and pinned.fg or page_fg
  t['navbar-fg'] = v.colour('atelier-chrome-fg') or atelier_theme_contrast(chrome_fg_source, t['navbar-bg'])
  t['navbar-surface'] = mix_rendered(t['navbar-bg'], t['navbar-fg'], 0.9)
  local soft_alpha = v.number('atelier-chrome-accent-soft-alpha') or 0.16
  local accent_source = v.colour('atelier-chrome-accent')
    or (pinned and pinned.accent)
    or page_accent
  local accent_ground = t['navbar-surface']
  if preset == 'quarto' and brand_primary then
    accent_ground = t['navbar-bg']
  end
  t['navbar-accent'] = v.colour('atelier-chrome-accent')
    or contrast_on_tint(accent_source, accent_ground, soft_alpha, CHROME_TEXT_RATIO)
  t['navbar-muted'] = v.colour('atelier-chrome-muted')
    or atelier_theme_contrast(M.mix(t['navbar-fg'], t['navbar-bg'], 0.65), t['navbar-surface'], CHROME_TEXT_RATIO)
  t['navbar-accent-soft'] = with_alpha(t['navbar-accent'], soft_alpha)
  t['navbar-accent-mark'] = contrast(accent_source, t['navbar-surface'], 3)
  t['navbar-surface-strong'] = mix_rendered(t['navbar-bg'], t['navbar-fg'], 0.8)
  t['navbar-accent-fill'] = contrast_all(accent_source, { t['navbar-bg'], t['navbar-surface-strong'] }, 3)
  t['navbar-on-accent'] = on(t['navbar-accent-fill'], t['navbar-bg'], t['navbar-fg'], 4.5)
  t['navbar-border'] = with_alpha(t['navbar-fg'], 0.2)
  t['navbar-control-border'] = with_alpha(t['navbar-fg'], 0.55)

  t['workshop-bar-bg'] = t['navbar-bg']
  t['workshop-bar-fg'] = t['navbar-fg']
  t['workshop-bar-muted'] = t['navbar-muted']
  t['workshop-bar-surface'] = t['navbar-surface']
  t['workshop-bar-track'] = mix_rendered(t['workshop-bar-bg'], t['workshop-bar-fg'], 0.8)
  t['workshop-bar-accent'] = contrast_all(accent_source, { t['workshop-bar-bg'], t['workshop-bar-track'] }, 3)
  t['workshop-bar-on-accent'] = on(t['workshop-bar-accent'], t['workshop-bar-bg'], t['workshop-bar-fg'], 4.5)
  t['workshop-bar-accent-text'] = t['navbar-accent']
  t['workshop-bar-border'] = t['navbar-border']

  local terminal = {
    bg = '#111418', fg = '#e6e8eb', muted = '#aeb6bf', border = '#2a3037',
    ['control-border'] = '#717a85', prompt = '#7cc4a3', dot = '#3a4048', highlight = '#1e252c',
  }
  for name, value in pairs(terminal) do
    t['terminal-' .. name] = v.colour('atelier-terminal-' .. name) or M.parse(value)
  end

  t['bg'] = page_bg
  t['fg'] = page_fg
  t['surface'] = mix_rendered(page_bg, page_fg, 0.96)
  t['surface-strong'] = mix_rendered(page_bg, page_fg, 0.9)
  t['border'] = mix_rendered(page_fg, page_bg, 0.14)
  t['control-border'] = contrast(M.mix(page_fg, page_bg, 0.55), page_bg, 3)
  t['accent-soft'] = mix_rendered(page_accent, page_bg, 0.13)
  t['accent-ink'] = contrast(M.mix(page_accent, page_fg, 0.72), t['accent-soft'], ACCENT_INK_RATIO)
  t['accent-mark'] = contrast(page_accent, page_bg, 3)
  local landing_surface = M.mix(page_bg, page_fg, 0.95)
  local text_surfaces = { page_bg, t['surface'], landing_surface }
  t['accent-text'] = contrast_all(page_accent, text_surfaces, 4.5)
  t['accent-fill'] = t['accent-mark']
  t['on-accent'] = on(t['accent-fill'], page_bg, page_fg, 4.5)
  t['code-ink'] = v.colour('atelier-code-ink') or contrast(t['accent-text'], t['surface-strong'], 4.5)
  local heading_source = v.colour('headings-color') or page_fg
  t['heading'] = contrast(M.mix(heading_source, page_bg, 0.9), page_bg, 4.5)
  t['shadow'] = with_alpha(BLACK, 0.45)
  t['overlay'] = with_alpha(BLACK, 0.6)
  t['link'] = v.colour('link-color') or t['accent-text']
  t['link-hover'] = contrast_all(M.mix(page_fg, t['link'], 0.2), text_surfaces, 4.5)
  if preset == 'terminal' and decoration_on(v.get('atelier-terminal-decoration')) then
    t['code-border'] = t['control-border']
  else
    t['code-border'] = t['border']
  end
  t['code-accent-mark'] = contrast_all(page_accent, { landing_surface, t['accent-soft'] }, 3)
  local muted_source = v.colour('secondary') or M.mix(page_fg, page_bg, 0.65)
  t['muted'] = v.colour('atelier-text-muted') or atelier_theme_contrast(muted_source, t['surface-strong'])

  t['focus'] = t['accent-ink']
  t['card-link'] = atelier_theme_contrast(t['link'], rendered(landing_surface))

  t['callout-border'] = hue_border(t['muted'], page_bg)
  t['callout-ink'] = hue_ink(t['muted'], page_fg, page_bg)
  local hues = {}
  for _, hue in ipairs(CALLOUT_HUES) do
    local colour = v.colour(hue.name) or M.parse(hue.default)
    hues[hue.callout] = colour
    t['callout-' .. hue.callout .. '-border'] = hue_border(colour, page_bg)
    t['callout-' .. hue.callout .. '-ink'] = hue_ink(colour, page_fg, page_bg)
  end

  if inputs.kit ~= nil then
    for name, token in pairs(M.KIT_NAMES) do
      t[name] = M.parse(inputs.kit[token])
    end
  end
  return t, { accent = page_accent, hues = hues }
end

-- Quarto's Lua `quarto.brand` API gives no access to the brand `defaults`, so
-- this reads the brand data from Quarto's internal `param('brand')`.
-- Upstream: https://github.com/quarto-dev/quarto-cli/issues/15383
-- Remove when: the minimum Quarto version includes the fix.

--- The brand of one scheme. A mode without its own brand uses the light
--- brand, as Quarto does.
--- @param scheme string The colour scheme, `light` or `dark`
--- @return table|nil
local function brand_mode(scheme)
  if type(_G.param) ~= 'function' then
    return nil
  end
  local brand = _G.param('brand')
  return brand and (brand[scheme] or brand.light)
end

--- Read the Bootstrap defaults that the brand sets for one colour scheme.
--- @param scheme string The colour scheme, `light` or `dark`
--- @return table The `defaults.bootstrap.defaults` table, empty when the brand sets none
function M.brand_defaults(scheme)
  local mode = brand_mode(scheme)
  local defaults = mode and mode.data and mode.data.defaults
  local bootstrap = defaults and defaults.bootstrap and defaults.bootstrap.defaults
  return type(bootstrap) == 'table' and bootstrap or {}
end

local function plain(value)
  if type(value) == 'table' or type(value) == 'userdata' then
    return pandoc.utils.stringify(value)
  end
  return value
end

--- The preset that the brand sets for one scheme, `default` when unset.
--- @param scheme string The colour scheme, `light` or `dark`
--- @return string
function M.preset(scheme)
  local preset = plain(M.brand_defaults(scheme)['atelier-preset'])
  if preset == nil or preset == '' then
    return 'default'
  end
  return tostring(preset)
end

--- Whether the terminal preset decoration is on for one scheme: the brand paints
--- the terminal preset, and `atelier-terminal-decoration` is not `false`.
--- @param scheme string The colour scheme, `light` or `dark`
--- @return boolean
function M.terminal_decoration(scheme)
  return M.preset(M.painted_scheme(scheme)) == 'terminal'
    and decoration_on(plain(M.brand_defaults(M.painted_scheme(scheme))['atelier-terminal-decoration']))
end

--- The Sass variables that the brand sets for one scheme: its Bootstrap
--- defaults first, then its colours, which win, as in the Sass layers.
--- @param scheme string The colour scheme, `light` or `dark`
--- @return table<string, any>
local function brand_variables(scheme)
  local values = {}
  for name, value in pairs(M.brand_defaults(scheme)) do
    values[name] = plain(value)
  end
  local mode = brand_mode(scheme)
  local processed = mode and mode.processedData
  local colours = processed and processed.color or {}
  local data_colour = mode and mode.data and mode.data.color or {}
  local palette = data_colour.palette or {}
  local theme_names = {
    background = 'body-bg', foreground = 'body-color', primary = 'primary', secondary = 'secondary',
    link = 'link-color',
  }
  local brand_sass, kept = {}, {}
  for name, value in pairs(colours) do
    if palette[name] ~= nil then
      local sass_name = 'brand-' .. name:gsub('[^%w_-]+', '-')
      brand_sass[sass_name] = value
      kept[sass_name] = value
    end
    if data_colour[name] ~= nil then
      brand_sass[theme_names[name] or name] = value
      if theme_names[name] ~= nil then
        kept[theme_names[name]] = value
      end
    end
  end
  for name, value in pairs(values) do
    local reference = colour_reference(value)
    if reference and brand_sass[reference] ~= nil then
      values[name] = brand_sass[reference]
    end
  end
  for name, value in pairs(kept) do
    values[name] = value
  end
  local typography = processed and processed.typography or {}
  local typography_colours = { headings = 'headings-color', link = 'link-color' }
  for role, sass_name in pairs(typography_colours) do
    local entry = typography[role]
    if type(entry) == 'table' and entry.color ~= nil then
      values[sass_name] = colours[entry.color] or entry.color
    end
  end
  return values
end

local preset_dark = {}

--- The scheme whose bundle paints the page: a preset that pins the page dark
--- paints both schemes with the dark bundle.
--- @param scheme string The colour scheme, `light` or `dark`
--- @return string
function M.painted_scheme(scheme)
  local preset = M.preset(scheme)
  if preset == 'default' or not PRESETS[preset] then
    return scheme
  end
  if preset_dark[preset] == nil then
    preset_dark[preset] = presets.read(preset, ctx).scheme == 'dark'
  end
  return preset_dark[preset] and 'dark' or scheme
end

--- The colour of a brand variable as `#rrggbb`, or nil when the brand does
--- not set it or sets a value that is not a colour.
--- @param v table The variables
--- @param name string
--- @param bg Colour The background under a translucent colour
--- @return string|nil
local function brand_hex(v, name, bg)
  local parsed = v.colour(name)
  return parsed and M.hex(parsed, bg)
end

--- The `kit` tokens that follow the brand primary colour on a preset, as
--- `html/chrome.scss` derives them, unless the brand sets the token itself.
--- @type table<string, string|false>
local FOLLOW_PRIMARY = {
  ['accent-text'] = false,
  link = 'link-color',
  ['chrome-accent'] = 'atelier-chrome-accent',
}

--- The `kit` tokens of a preset other than `default`: the preset file, with
--- each colour that the brand sets for a variable of `M.PRESET_VARIABLES` or
--- for a callout hue on top. A brand primary colour also gives the tokens of
--- `FOLLOW_PRIMARY`. Only a lifted preset or brand colour is listed.
--- @param preset string
--- @param scheme string The painted scheme
--- @param vars table<string, any> The brand variables
--- @return table<string, string> tokens
--- @return KitLift[] lifted
local function preset_kit(preset, scheme, vars)
  local v = variables(vars)
  local white = M.parse('#ffffff')
  local overrides, derived = {}, {}
  for token, name in pairs(M.PRESET_VARIABLES) do
    overrides[token] = brand_hex(v, name, white)
  end
  overrides['chrome-accent'] = brand_hex(v, 'atelier-chrome-accent', white)
    or brand_hex(v, 'atelier-chrome-' .. (v.get('atelier-chrome') or 'dark') .. '-accent', white)
  overrides.muted = overrides.muted or brand_hex(v, 'secondary', white)
  for _, hue in ipairs(CALLOUT_HUES) do
    overrides[hue.callout] = brand_hex(v, 'brand-' .. hue.name, white) or overrides[hue.callout]
  end
  if overrides.accent ~= nil then
    for token, name in pairs(FOLLOW_PRIMARY) do
      if overrides[token] == nil and not (name and brand_hex(v, name, white)) then
        overrides[token] = overrides.accent
        derived[token] = true
      end
    end
  end
  local tokens, lifted = kit.resolve({ preset = preset }, scheme, overrides, {}, ctx)
  local listed = {}
  for _, lift in ipairs(lifted) do
    if not derived[lift.token] then
      listed[#listed + 1] = lift
    end
  end
  return tokens, listed
end

--- The `kit` tokens of the `default` preset: the brand base colours, with the
--- Atelier tokens of `M.KIT_NAMES` as given colours, so the common tokens
--- keep the Atelier look. A brand chrome accent or a pinned chrome also gives
--- the chrome accent of the HTML navbar to the `chrome-accent` token. Only a
--- lifted brand colour is listed.
--- @param scheme string The painted scheme
--- @param vars table<string, any> The brand variables
--- @return table<string, string> tokens
--- @return KitLift[] lifted
local function default_kit(scheme, vars)
  local t, base = M.resolve({ scheme = scheme, preset = 'default', variables = vars })
  local hues = {}
  for name, colour in pairs(base.hues) do
    hues[name] = M.hex(colour, t.bg)
  end
  local overrides = {}
  for name, token in pairs(M.KIT_NAMES) do
    overrides[token] = M.hex(t[name], t.bg)
  end
  local v = variables(vars)
  local chrome = v.get('atelier-chrome')
  if v.colour('atelier-chrome-accent') ~= nil or chrome == 'light' or chrome == 'dark' then
    overrides['chrome-accent'] = M.hex(t['navbar-accent'], t.bg)
  end
  local source = { base = { paper = overrides.paper, ink = overrides.ink, accent = M.hex(base.accent, t.bg), hues = hues } }
  local tokens, lifted = kit.resolve(source, scheme, overrides, {}, ctx)
  local from_brand = {}
  for _, lift in ipairs(lifted) do
    local name = USER_COLOURS[lift.token]
    if name ~= nil and brand_hex(v, name, t.bg) == lift.from then
      from_brand[#from_brand + 1] = lift
    end
  end
  return tokens, from_brand
end

--- The `kit` tokens of the document for one colour scheme, and the brand or
--- preset colours that were lifted to reach their contrast goal.
--- @param scheme string The colour scheme, `light` or `dark`
--- @return table<string, string> tokens Hex colours by `kit` token
--- @return KitLift[] lifted
function M.kit(scheme)
  local painted = M.painted_scheme(scheme)
  local preset = M.preset(painted)
  if preset == 'default' or not PRESETS[preset] then
    return default_kit(painted, brand_variables(painted))
  end
  return preset_kit(preset, painted, brand_variables(painted))
end

--- Tell whether a value is written as a CSS colour: hex, a named colour, or
--- a colour function such as `rgb()` or `oklch()`.
--- @param value any
--- @return boolean
local function looks_like_css_colour(value)
  if type(value) ~= 'string' then
    return false
  end
  local text = value:lower():gsub('^%s+', ''):gsub('%s+$', '')
  return text:match('^#%x+$') ~= nil or colour_mod.is_named_colour(text) or text:match('^[%a-]+%(.*%)$') ~= nil
end

--- The page background that the bundle of one scheme is painted with, as
--- the brand or the preset writes it, so that a brand colour keeps its
--- spelling. The dark bundle replaces a missing or light-toned value with the
--- Atelier dark page colour, as `html/dark.scss` does.
--- @param scheme string The colour scheme, `light` or `dark`
--- A value that is not a CSS colour, such as a Sass expression, gives no
--- light background and the Atelier dark one. A CSS colour that the module
--- cannot read, such as `oklch()`, is kept in the light scheme. In the dark
--- scheme its tone is unknown, so it gives no background.
--- @return string|nil The colour, or nil when the light bundle has none
function M.page_background(scheme)
  local background = plain(brand_variables(scheme)['body-bg'])
  if background ~= nil and not looks_like_css_colour(background) then
    background = nil
  elseif background == nil and M.preset(scheme) ~= 'default' then
    background = M.kit(scheme).paper
  end
  if scheme == 'dark' then
    if background == nil then
      return ATELIER_DARK.bg
    end
    local parsed = M.parse(background)
    if parsed == nil then
      return nil
    end
    if M.tone(parsed) == 'light' then
      return ATELIER_DARK.bg
    end
  end
  return background
end

--- The scheme of a Typst document or of a Reveal.js deck, which has one
--- scheme: dark when `brand-mode` is `dark`, else light.
--- @param meta table The document metadata
--- @return string `light` or `dark`
function M.document_scheme(meta)
  if meta['brand-mode'] ~= nil and pandoc.utils.stringify(meta['brand-mode']) == 'dark' then
    return 'dark'
  end
  return 'light'
end

--- The resolved tokens of the document for one colour scheme.
--- @param scheme string The colour scheme, `light` or `dark`
--- @return table<string, Colour>
function M.tokens(scheme)
  local painted = M.painted_scheme(scheme)
  local preset = M.preset(painted)
  return (M.resolve({ scheme = painted, preset = preset, variables = brand_variables(painted), kit = M.kit(scheme) }))
end

--- The fonts of each preset, as `html/presets.scss` sets them, for the
--- formats with no Sass. A brand font wins. Each name is the family name in
--- the TTF name table of the bundled font, because Typst finds a font by that
--- name and the CSS `@font-face` rules of `fonts/fonts.css` use the same name.
--- @type table<string, table<string, string>>
M.PRESET_FONTS = {
  default = {
    base = 'Atkinson Hyperlegible Next',
    headings = 'Atkinson Hyperlegible Next',
    monospace = 'Atkinson Hyperlegible Mono',
  },
  quarto = {
    base = 'Atkinson Hyperlegible Next',
    headings = 'Fraunces 72pt SuperSoft',
    monospace = 'Atkinson Hyperlegible Mono',
  },
  terminal = { base = 'JetBrains Mono', headings = 'JetBrains Mono', monospace = 'JetBrains Mono' },
}

--- The brand typography roles that set each font role.
--- @type table<string, string[]>
local BRAND_FONT_ROLES = {
  base = { 'base' },
  headings = { 'headings' },
  monospace = { 'monospace', 'monospace-block', 'monospace-inline' },
}

--- Tell whether the brand of a scheme sets a font role, so that the font of
--- the preset gives way to it. Reads the brand of that scheme only, with no
--- fallback to the light brand.
--- @param scheme string `light` or `dark`
--- @param role string `base`, `headings` or `monospace`
--- @param exact boolean|nil Read only the brand role named `role`. In HTML,
---   `monospace-block` and `monospace-inline` set code blocks or inline code
---   only, and the rest of the page keeps the `monospace` font.
--- @return boolean
function M.brand_sets_font(scheme, role, exact)
  if not quarto.brand.has_mode(scheme) then
    return false
  end
  for _, name in ipairs(exact and { role } or BRAND_FONT_ROLES[role]) do
    local typography = quarto.brand.get_typography(scheme, name)
    if typography ~= nil and typography.family ~= nil then
      return true
    end
  end
  return false
end

--- The shape of the workshop blocks of one preset, in CSS px, for every
--- format: the corner radius of a block and the width of the start bar of a
--- checkpoint. The terminal preset has square blocks.
--- @param preset string `default`, `quarto` or `terminal`
--- @return { ['block-radius']: number, ['checkpoint-bar']: number }
function M.geometry(preset)
  return {
    ['block-radius'] = preset == 'terminal' and 0 or 12,
    ['checkpoint-bar'] = 4,
  }
end

local highlighting_themes = nil

--- The token styles of the highlighting theme of one preset and scheme.
--- These are the colours of the `.theme` file. `html/highlighting.scss` also
--- holds each colour at 4.5:1 on the code backgrounds, so a caller that paints
--- code must do the same with the backgrounds it uses.
--- @param preset string `default`, `quarto` or `terminal`
--- @param scheme string `light` or `dark`
--- @return table<string, { color: string, bold: boolean, italic: boolean, underline: boolean }>
function M.highlighting(preset, scheme)
  highlighting_themes = highlighting_themes or dofile(HERE .. 'highlighting/tokens.lua')
  local styles = highlighting_themes[preset] and highlighting_themes[preset][scheme]
  if styles == nil then
    ctx.stop('palette: no highlighting theme for preset "' .. tostring(preset) ..
      '" and scheme "' .. tostring(scheme) .. '".')
  end
  return styles
end

return M
