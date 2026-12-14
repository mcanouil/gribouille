--- Clip - Core
--- @module "clip-core"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Options, sidecar file and accessibility checks of the clip shortcode.
--- @description Reads the arguments of the shortcode into a `Clip`, fills the
--- empty text fields from the sidecar file, and checks the clip.
--- The module does not write output: the writers do that from the `Clip`.

--- @class ClipTrack
--- @field src string Path of the WebVTT file, as written.
--- @field lang string Language tag of the track.
--- @field label string Name of the track that the browser shows.

--- @class Clip
--- @field src string|nil Absolute path of the clip file.
--- @field src_rel string|nil Path of the clip file, as written.
--- @field input_dir string Directory of the input file.
--- @field page string|nil Path of the input file, when Quarto gives it.
--- @field lang string|nil Language tag of the document.
--- @field poster string|nil Path of the cover image, as written.
--- @field aria_label string|nil Short name of the clip.
--- @field description string|nil Longer description of the clip.
--- @field transcript string|nil Transcript: a file path or the text itself, as written.
--- @field captions ClipTrack[] Captions tracks.
--- @field descriptions ClipTrack[] Descriptions tracks.
--- @field chapters ClipTrack[] Chapters tracks.
--- @field href string|nil URL of the clip, for formats without video.
--- @field figcaption string|nil Visible line under the clip.
--- @field autoplay boolean The clip starts on its own.
--- @field loop boolean The clip starts again when it ends.
--- @field muted boolean The clip plays without sound: asked for, or implied by `autoplay` or `loop`.
--- @field preload string|nil As written.
--- @field start string|nil As written.
--- @field width string|nil As written.
--- @field height string|nil As written.
--- @field duration number|nil Length of the clip in seconds, from the sidecar file.
--- @field strict boolean Each accessibility warning is an error.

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
local log = load_sibling('_vendor/quarto-lua-modules/logging.lua')

--- @type table<string, boolean> The options that can be written as a bare word.
local FLAGS = { autoplay = true, loop = true, muted = true, controls = true, strict = true }

--- @type string[] The options that name the clip, the first that is set wins.
local NAME_KEYS = { 'aria-label', 'title', 'alt' }

--- @type string Language of a track when neither its file name nor the document gives one.
local DEFAULT_LANG = 'en'

local M = {}

--- @type string An example of a correct call, shown in the error messages.
M.USAGE = '{{< clip src=demo.mp4 poster=demo.png aria-label="What the clip shows." >}}'

--- @type table Metatable of the errors that this module raises: `tostring` gives the message.
local STOP = { __tostring = function(stop) return stop.message end }

--- Stop with a message, and no file position before it.
--- Quarto 1.12 replaces the global `error` with a function that logs and
--- returns (`filters/common/log.lua` in quarto-cli), so `error` does not stop
--- the code in a render. `assert` writes a file position before a text
--- message, and leaves a table as it is.
--- The writers use it too.
--- @param message string
function M.stop(message)
  assert(false, setmetatable({ message = message }, STOP))
end

local _stop = M.stop

--- Convert a shortcode value to text.
--- Quarto gives empty `pandoc.Inlines` for a missing keyword argument.
--- @param value any
--- @return string|nil text `nil` when the value is missing or empty
local function _text(value)
  if value == nil then
    return nil
  end
  local text = type(value) == 'string' and value or str.stringify(value)
  text = str.trim(text)
  if text == '' then
    return nil
  end
  return text
end

--- Read the `quarto` global, which the unit tests do not have.
--- @param ... string Keys to follow from the global
--- @return any value `nil` when a key is missing
local function _quarto_value(...)
  local value = rawget(_G, 'quarto')
  for _, key in ipairs({ ... }) do
    if type(value) ~= 'table' then
      return nil
    end
    value = value[key]
  end
  return value
end

--- Raise the error for a call that names more than one clip file.
--- @param first string
--- @param second string
local function _two_files(first, second)
  _stop(string.format(
    'The clip shortcode names two files, "%s" and "%s". Write one clip file. Usage: %s',
    first, second, M.USAGE))
end

--- Read the bare arguments and the flags of a shortcode call.
--- A bare argument that is not a flag is the clip file.
--- @param args table Positional arguments
--- @param kwargs table Named keyword arguments
--- @return table<string, boolean> flags Only the flags that the call sets
--- @return string|nil src The clip file, as written
local function _flags_and_src(args, kwargs)
  local flags = {}
  local src = nil
  for _, arg in ipairs(args or {}) do
    local word = _text(arg)
    if word ~= nil and FLAGS[word] then
      flags[word] = true
    elseif word ~= nil then
      if src ~= nil and src ~= word then
        _two_files(src, word)
      end
      src = word
    end
  end
  for name in pairs(FLAGS) do
    local value = _text(kwargs[name])
    if value == 'true' then
      flags[name] = true
    elseif value == 'false' then
      flags[name] = false
    elseif value ~= nil then
      _stop(string.format(
        'The clip option "%s" has the value "%s". Write %s, %s=true or %s=false.',
        name, value, name, name, name))
    end
  end
  local named = _text(kwargs.src)
  if src ~= nil and named ~= nil and src ~= named then
    _two_files(src, named)
  end
  return flags, src or named
end

--- Read `extensions.clip.strict` from the document or project metadata.
--- @param meta table Document metadata
--- @return boolean strict
local function _meta_strict(meta)
  local extensions = meta and meta.extensions
  local options = type(extensions) == 'table' and extensions[EXTENSION_NAME] or nil
  if type(options) ~= 'table' or options.strict == nil then
    return false
  end
  return options.strict == true or _text(options.strict) == 'true'
end

--- Read the language tag in a file name such as `demo.pt-BR.vtt`.
--- @param path string
--- @return string|nil lang
local function _lang_of(path)
  local stem = path:gsub('%.[^./\\]+$', '')
  return stem:match('%.(%a%a%a?)$') or stem:match('%.(%a%a%a?%-[%w%-]+)$')
end

--- Read a list of WebVTT files, separated by commas.
--- @param value any Shortcode value
--- @param document_lang string|nil Language of the document
--- @return ClipTrack[] tracks
local function _tracks(value, document_lang)
  local tracks = {}
  local text = _text(value)
  if text == nil then
    return tracks
  end
  for _, item in ipairs(str.split(text, ',')) do
    local src = _text(item)
    if src ~= nil then
      local lang = _lang_of(src) or document_lang or DEFAULT_LANG
      tracks[#tracks + 1] = { src = src, lang = lang, label = lang }
    end
  end
  return tracks
end

--- Test that a path is a file that can be read.
--- @param path string
--- @return boolean
function M.is_file(path)
  local file = io.open(path, 'rb')
  if file == nil then
    return false
  end
  local _, read_error = file:read(0)
  file:close()
  return read_error == nil
end

--- Name a clip and its page for a message.
--- The writers use it too.
--- @param clip Clip
--- @return string
function M.where(clip)
  local text = string.format('"%s"', clip.src_rel or '')
  if clip.page ~= nil then
    text = text .. string.format(' in "%s"', clip.page)
  end
  return text
end

local _where = M.where

--- Test that a path is a URL, which is not a file of the project.
--- @param path string
--- @return boolean
function M.is_remote(path)
  return path:match('^%a[%w+.-]*:') ~= nil or path:sub(1, 2) == '//'
end

--- Report an accessibility warning.
--- The shortcode and the tests can replace this function.
--- @param message string
function M.warn(message)
  log.log_warning(EXTENSION_NAME, message)
end

--- Name the input file, from the project root when the page is in a project.
--- @return string|nil page `nil` when Quarto does not give the input file
function M.page()
  local file = _quarto_value('doc', 'input_file')
  local root = _quarto_value('project', 'directory')
  if file == nil or root == nil then
    return file
  end
  return pandoc.path.make_relative(file, root)
end

--- Build the absolute path of a file that the shortcode names.
--- A path that starts with `/` is read from the project root, as Quarto does.
--- With no project, it is read from the directory of the input file.
--- @param path string Path as written in the shortcode
--- @param input_dir string Directory of the input file
--- @return string absolute
function M.resolve(path, input_dir)
  local base = input_dir
  local relative = path
  if path:sub(1, 1) == '/' then
    base = _quarto_value('project', 'directory') or input_dir
    relative = path:gsub('^/+', '')
  end
  return pandoc.path.join({ base, relative })
end

--- Write a path for the output, from the folder of the page.
--- A path that starts with `/` is made relative to the folder of the page, so
--- that it is correct where the page is, and not only at the project root.
--- A URL and a relative path are kept as written.
--- @param path string Path as written in the shortcode
--- @param clip Clip
--- @return string path
function M.url(path, clip)
  if M.is_remote(path) or path:sub(1, 1) ~= '/' then
    return path
  end
  local relative = pandoc.path.make_relative(M.resolve(path, clip.input_dir), clip.input_dir, true)
  return (relative:gsub('\\', '/'))
end

--- Check that a file that an option names exists.
--- A URL is not checked.
--- Raises an error that names the option, the file and the page when the file does not exist.
--- @param path string Path as written in the shortcode
--- @param option string Name of the option that holds the path
--- @param clip Clip
--- @return string|nil absolute The absolute path, or `nil` for a URL
function M.check_file(path, option, clip)
  if M.is_remote(path) then
    return nil
  end
  local absolute = M.resolve(path, clip.input_dir)
  if not M.is_file(absolute) then
    _stop(string.format(
      'The "%s" file "%s" of the clip %s does not exist: no file at "%s". ' ..
      'Check "%s". The path starts from the folder of the page, or from the project root when it starts with "/".',
      option, path, _where(clip), absolute, option))
  end
  return absolute
end

--- Read the sidecar file of a clip: `<src without extension>.json`, next to the clip file.
--- The file can hold `aria-label`, `description`, `transcript` and `duration` (seconds).
--- @param clip Clip
--- @return table|nil data `nil` when the clip has no sidecar file
function M.sidecar(clip)
  if clip.src == nil then
    return nil
  end
  local path = clip.src:gsub('%.[^./\\]+$', '') .. '.json'
  local file = io.open(path, 'r')
  if file == nil then
    return nil
  end
  local text = file:read('a')
  file:close()
  local ok, data = pcall(pandoc.json.decode, text or '', false)
  if not ok then
    _stop(string.format('The sidecar file "%s" is not valid JSON. Correct it, or remove it.', path))
  end
  if type(data) ~= 'table' or #data > 0 then
    _stop(string.format(
      'The sidecar file "%s" must hold a JSON object, such as {"aria-label": "...", "duration": 4}.', path))
  end
  return data
end

--- Read the arguments of the shortcode into a `Clip`.
--- An option that is empty takes its value from the sidecar file.
--- @param args table Positional arguments: the bare flags, and the clip file when `src` is not written
--- @param kwargs table Named keyword arguments
--- @param meta table Document metadata
--- @param input_dir string Directory of the input file
--- @return Clip clip
function M.parse(args, kwargs, meta, input_dir)
  local flags, src_rel = _flags_and_src(args, kwargs)
  local document_lang = _text(meta and meta.lang)

  local strict = flags.strict
  if strict == nil then
    strict = _meta_strict(meta)
  end

  local aria_label
  for _, key in ipairs(NAME_KEYS) do
    aria_label = aria_label or _text(kwargs[key])
  end

  local autoplay = flags.autoplay == true
  local loop = flags.loop == true

  --- @type Clip
  local clip = {
    src = src_rel and M.resolve(src_rel, input_dir) or nil,
    src_rel = src_rel,
    input_dir = input_dir,
    page = M.page(),
    lang = document_lang,
    poster = _text(kwargs.poster),
    aria_label = aria_label,
    description = _text(kwargs.description),
    transcript = _text(kwargs.transcript),
    captions = _tracks(kwargs.captions, document_lang),
    descriptions = _tracks(kwargs.descriptions, document_lang),
    chapters = _tracks(kwargs.chapters, document_lang),
    href = _text(kwargs.href),
    figcaption = _text(kwargs.figcaption),
    autoplay = autoplay,
    loop = loop,
    muted = flags.muted == true or autoplay or loop,
    preload = _text(kwargs.preload),
    start = _text(kwargs.start),
    width = _text(kwargs.width),
    height = _text(kwargs.height),
    duration = nil,
    strict = strict,
  }

  local data = M.sidecar(clip)
  if data ~= nil then
    clip.aria_label = clip.aria_label or _text(data['aria-label'])
    clip.description = clip.description or _text(data.description)
    clip.transcript = clip.transcript or _text(data.transcript)
    clip.duration = tonumber(data.duration)
  end

  return clip
end

--- Check a clip.
--- Raises an error when the clip has no `src`, or when the file does not exist.
--- Warns when the clip has no short name, or can play sound and has no captions.
--- With `strict`, the warnings are one error.
--- @param clip Clip
function M.validate(clip)
  if clip.src == nil then
    local page = clip.page and string.format(' in "%s"', clip.page) or ''
    _stop(string.format('The clip shortcode%s has no "src". Usage: %s', page, M.USAGE))
  end
  if not M.is_file(clip.src) then
    _stop(string.format(
      'The clip file %s does not exist: no file at "%s". ' ..
      'Check "src". The path starts from the folder of the page, or from the project root when it starts with "/".',
      _where(clip), clip.src))
  end

  local findings = {}
  if clip.aria_label == nil then
    findings[#findings + 1] = string.format(
      'The clip %s has no short name. Add aria-label="..." to the shortcode, ' ..
      'or "aria-label" to the sidecar file "%s".',
      _where(clip), clip.src_rel:gsub('%.[^./\\]+$', '') .. '.json')
  end
  if not clip.muted and #clip.captions == 0 then
    findings[#findings + 1] = string.format(
      'The clip %s can play sound and has no captions (WCAG 1.2.2). ' ..
      'Add captions=<file>.vtt, or add the muted flag when the clip has no sound.',
      _where(clip))
  end

  if #findings == 0 then
    return
  end
  if clip.strict then
    _stop(table.concat(findings, '\n'))
  end
  for _, finding in ipairs(findings) do
    M.warn(finding)
  end
end

return M
