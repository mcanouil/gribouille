--- Clip - HTML writer
--- @module "clip-html"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief HTML output of the clip shortcode.
--- @description Writes a `Clip` as a `<video>` element with its controls,
--- inside a `<figure>`, with the description and the transcript after it.
--- The `autoplay` attribute is never written: `clip.js` starts a clip only
--- when the reader allows motion.

--- Extension name constant
local EXTENSION_NAME = 'clip'

--- Load a sibling module from the same directory as this file.
--- The module is read by its file path, because `require` finds an absolute
--- path only in a Quarto render, and the unit tests run in `quarto pandoc lua`.
--- @param filename string The sibling module filename
--- @return table The loaded module
local function load_sibling(filename)
  local source = debug.getinfo(1, 'S').source:sub(2)
  local path = (source:match('(.*[/\\])') or '') .. filename
  if package.loaded[path] == nil then
    package.loaded[path] = dofile(path)
  end
  return package.loaded[path]
end

local str = load_sibling('_vendor/quarto-lua-modules/string.lua')
local html = load_sibling('_vendor/quarto-lua-modules/html.lua')
local core = load_sibling('clip-core.lua')

--- @type string Directory of the extension, with the separator at its end.
local EXTENSION_DIR = debug.getinfo(1, 'S').source:sub(2):match('(.*[/\\])') or ''

--- @type string Language of the labels when the document language has no file.
local DEFAULT_LANG = 'en'

--- @type table<string, string> Media type of a clip file, by its extension.
local MEDIA_TYPES = { mp4 = 'video/mp4', m4v = 'video/mp4', webm = 'video/webm', ogv = 'video/ogg' }

--- @type table<string, string> Name of a language in that language, for the label of a track.
local LANGUAGE_NAMES = { en = 'English', fr = 'Français', de = 'Deutsch', es = 'Español' }

--- @type string[] The kinds of track, in the order they are written.
local TRACK_KINDS = { 'captions', 'descriptions', 'chapters' }

--- @type integer Number of clips written in this document.
local clip_count = 0

--- @type table<string, table<string, string>|false> Labels already read, by language tag.
local language_cache = {}

local _where = core.where
local _is_remote = core.is_remote
local _url = core.url

--- Register a file of the project, so that Quarto copies it with the page.
--- Quarto copies the file of a `<source>` element, and not a cover image or a track.
--- It also does not copy the file of a `<source>` whose path ends with a media fragment (`#t=2`).
--- Raises an error when the file does not exist.
--- @param path string Path as written in the shortcode
--- @param option string Name of the option that holds the path
--- @param clip Clip
local function _add_resource(path, option, clip)
  local absolute = core.check_file(path, option, clip)
  if absolute == nil then
    return
  end
  local quarto_doc = rawget(_G, 'quarto') and quarto.doc
  if quarto_doc and quarto_doc.add_resource then
    quarto_doc.add_resource(absolute)
  end
end

--- Read one language file of the extension.
--- @param lang string Language tag, or `en` for `_language.yml`
--- @return table<string, string>|false labels `false` when the language has no file
local function _read_language(lang)
  if language_cache[lang] ~= nil then
    return language_cache[lang]
  end
  local name = lang == DEFAULT_LANG and '_language.yml' or ('_language-' .. lang .. '.yml')
  local file = io.open(EXTENSION_DIR .. name, 'r')
  local labels = false
  if file ~= nil then
    local text = file:read('a')
    file:close()
    labels = {}
    for key, value in pairs(pandoc.read('---\n' .. text .. '\n---\n', 'markdown-smart').meta) do
      labels[key] = str.stringify(value)
    end
  end
  language_cache[lang] = labels
  return labels
end

--- Read a label in the language of the document.
--- The order is: the `language` value of the document, the file of the
--- language tag, the file of its language (`fr` for `fr-CA`), then English.
--- @param key string Key of the label, such as `clip-description`
--- @param lang string|nil Language tag of the document
--- @return string label
local function _label(key, lang)
  local quarto_doc = rawget(_G, 'quarto') and quarto.doc
  local override = quarto_doc and quarto_doc.language and quarto_doc.language[key]
  if override ~= nil then
    local text = type(override) == 'string' and override or str.stringify(override)
    if text ~= '' then
      return text
    end
  end
  local tags = {}
  if lang ~= nil and lang:match('^[%w%-]+$') then
    tags = { lang, lang:match('^(%a+)') }
  end
  tags[#tags + 1] = DEFAULT_LANG
  for _, tag in ipairs(tags) do
    local labels = _read_language(tag)
    if labels and labels[key] ~= nil and labels[key] ~= '' then
      return labels[key]
    end
  end
  return key
end

--- Write one attribute, with a space before it.
--- @param name string
--- @param value string|nil With no value, the attribute is a bare word
--- @return string
local function _attribute(name, value)
  if value == nil then
    return ' ' .. name
  end
  return string.format(' %s="%s"', name, str.escape_attribute(value))
end

--- Write the `<source>` element of a clip.
--- `start` is a media fragment (`#t=2`), so the clip starts there with no script.
--- @param clip Clip
--- @return string
local function _source(clip)
  local src = _url(clip.src_rel, clip)
  if clip.start ~= nil then
    local start = tonumber(clip.start)
    if start == nil or start < 0 then
      core.stop(string.format(
        'The "start" option of the clip %s has the value "%s". Write a time in seconds, such as start=2.',
        _where(clip), clip.start))
    end
    src = src .. '#t=' .. clip.start
  end
  local extension = clip.src_rel:match('%.(%w+)$')
  local media_type = extension and MEDIA_TYPES[extension:lower()] or nil
  local attributes = _attribute('src', src)
  if media_type ~= nil then
    attributes = attributes .. _attribute('type', media_type)
  end
  return '<source' .. attributes .. '>'
end

--- Write the `<track>` elements of a clip.
--- The first captions track is the default one, so the captions show without a choice from the reader.
--- @param clip Clip
--- @return string[] lines
local function _tracks(clip)
  local lines = {}
  for _, kind in ipairs(TRACK_KINDS) do
    for index, track in ipairs(clip[kind]) do
      _add_resource(track.src, kind, clip)
      local label = track.label
      if label == track.lang then
        label = LANGUAGE_NAMES[track.lang:lower()] or track.lang
      end
      local attributes = _attribute('kind', kind) .. _attribute('src', _url(track.src, clip)) ..
          _attribute('srclang', track.lang) .. _attribute('label', label)
      if kind == 'captions' and index == 1 then
        attributes = attributes .. _attribute('default')
      end
      lines[#lines + 1] = '<track' .. attributes .. '>'
    end
  end
  return lines
end

--- Write the size of a clip.
--- A number of pixels is an attribute. Another size, such as `50%`, is a style.
--- @param clip Clip
--- @return string attributes
local function _size(clip)
  local attributes, style = '', {}
  for _, name in ipairs({ 'width', 'height' }) do
    local value = clip[name]
    if value ~= nil and value:match('^%d+$') then
      attributes = attributes .. _attribute(name, value)
    elseif value ~= nil then
      style[#style + 1] = name .. ': ' .. value:gsub(';+$', '') .. ';'
    end
  end
  if #style > 0 then
    attributes = attributes .. _attribute('style', table.concat(style, ' '))
  end
  return attributes
end

--- Read the transcript of a clip as HTML.
--- The option is a file, read as Markdown, or the text itself.
--- @param clip Clip
--- @return string html
local function _transcript(clip)
  local text = clip.transcript
  if not _is_remote(text) then
    local absolute = core.resolve(text, clip.input_dir)
    if core.is_file(absolute) then
      local file = assert(io.open(absolute, 'r'))
      text = file:read('a')
      file:close()
    elseif text:match('^%S+%.%w+$') then
      core.stop(string.format(
        'The "transcript" file "%s" of the clip %s does not exist: no file at "%s". ' ..
        'Check "transcript", or write the text itself.',
        text, _where(clip), absolute))
    end
  end
  local written = pandoc.write(pandoc.read(text, 'markdown+autolink_bare_uris'), 'html')
  return (written:gsub('%s+$', ''))
end

--- Write a `<details>` element that is closed until the reader opens it.
--- @param kind string `description` or `transcript`
--- @param summary string Visible name of the element
--- @param body string HTML content
--- @param id string|nil Identifier of the content
--- @return string
local function _details(kind, summary, body, id)
  return string.format(
    '<details class="clip-details clip-%s">\n<summary>%s</summary>\n<div%s>\n%s\n</div>\n</details>',
    kind, str.escape_html(summary), id and _attribute('id', id) or '', body)
end

local M = {}

--- Write a clip as HTML.
--- Raises an error when a cover image, a track or a transcript file does not exist.
--- @param clip Clip A clip that `validate` accepts
--- @return pandoc.RawBlock block
function M.render(clip)
  _add_resource(clip.src_rel, 'src', clip)
  local source = _source(clip)
  local tracks = _tracks(clip)
  local transcript = clip.transcript and _transcript(clip) or nil
  if clip.poster ~= nil then
    _add_resource(clip.poster, 'poster', clip)
  end

  html.ensure_html_dependency({
    name = EXTENSION_NAME,
    scripts = { 'clip.js' },
    stylesheets = { 'clip.css' },
  })

  clip_count = clip_count + 1
  local id = EXTENSION_NAME .. '-' .. clip_count
  local description_id = id .. '-description'

  local video = '<video class="clip-video" data-clip'
  if clip.autoplay then
    video = video .. _attribute('data-clip-autoplay')
  end
  video = video .. _attribute('controls') .. _attribute('playsinline')
  if clip.muted then
    video = video .. _attribute('muted')
  end
  if clip.loop then
    video = video .. _attribute('loop')
  end
  if clip.start ~= nil then
    -- With `embed-resources`, Pandoc writes the clip as a data URI and drops
    -- the media fragment, so `clip.js` reads the start time from here.
    video = video .. _attribute('data-clip-start', clip.start)
  end
  if clip.preload ~= nil then
    video = video .. _attribute('preload', clip.preload)
  end
  if clip.poster ~= nil then
    video = video .. _attribute('poster', _url(clip.poster, clip))
  end
  if clip.aria_label ~= nil then
    video = video .. _attribute('aria-label', clip.aria_label)
  end
  if clip.description ~= nil then
    video = video .. _attribute('aria-describedby', description_id)
  end
  video = video .. _size(clip) .. '>'

  local lines = {
    string.format('<div class="clip%s" id="%s">', clip.poster and ' clip-has-poster' or '', id),
    '<figure class="clip-figure">',
    video,
    source,
  }
  for _, track in ipairs(tracks) do
    lines[#lines + 1] = track
  end
  lines[#lines + 1] = '</video>'
  if clip.poster ~= nil then
    lines[#lines + 1] = '<img class="clip-print"' .. _attribute('src', _url(clip.poster, clip)) ..
        _attribute('alt', clip.aria_label or '') .. '>'
  end
  if clip.figcaption ~= nil then
    lines[#lines + 1] = '<figcaption>' .. str.escape_html(clip.figcaption) .. '</figcaption>'
  end
  lines[#lines + 1] = '</figure>'
  if clip.description ~= nil then
    lines[#lines + 1] = _details(
      'description', _label('clip-description', clip.lang),
      '<p>' .. str.escape_html(clip.description) .. '</p>', description_id)
  end
  if transcript ~= nil then
    lines[#lines + 1] = _details('transcript', _label('clip-transcript', clip.lang), transcript, nil)
  end
  lines[#lines + 1] = '</div>'

  return pandoc.RawBlock('html', table.concat(lines, '\n'))
end

return M
