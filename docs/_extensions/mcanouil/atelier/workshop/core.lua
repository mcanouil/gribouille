--- Atelier - Workshop Core
--- @module "workshop/core"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief The format-neutral part of the workshop mode.
--- @description Reads the page model (mode, duration, labels) and the course
--- model (the sidebar that lists the page and the durations of its pages).
--- Each reader returns plain data, and the writer of each format turns that
--- data into its output. The workshop blocks and the terminal blocks are the
--- common `workshop.lua` and `terminal.lua`. This module writes no output.

local kit = require(quarto.utils.resolve_path('kit.lua'):gsub('%.lua$', ''))
local ctx = kit.ctx
local workshop = kit.loader.common('workshop')
local meta_mod = kit.loader.vendor('metadata')

local M = {}

--- Modes that `extensions.atelier.mode` accepts.
--- @type string
local MODE_DOCUMENTATION = 'documentation'
--- @type string
M.MODE_WORKSHOP = 'workshop'

--- Page file extensions whose front matter holds a duration, in lower case.
--- @type table<string, boolean>
local FRONT_MATTER_EXTENSIONS = { qmd = true, md = true, rmd = true }

--- Page file extensions that Quarto renders through this filter, so such a
--- page can be in workshop mode. A notebook reads its metadata from a raw cell.
--- The extensions are in lower case.
--- @type table<string, boolean>
local RENDERED_EXTENSIONS = { qmd = true, md = true, rmd = true, ipynb = true }

--- Keys of the labels, without the `atelier-` prefix, in output order.
--- The text comes from the `language` files.
--- @type table<integer, string>
local LABELS = {
  'reading-bar',
  'reading-progress',
  'reading-position',
  'workshop-bar',
  'workshop-progress',
  'workshop-position',
  'workshop-total',
  'workshop-completed',
  'workshop-reset',
  'workshop-reset-title',
  'workshop-reset-text',
  'workshop-reset-keep',
  'previous',
  'next',
  'timer-label',
  'timer-pause',
  'toc-read',
  'toc-module-read',
  'workshop-author-single',
  'workshop-author-plural',
  'workshop-published',
  'workshop-modified',
}

--- Keys of the common duration labels, without the `kit-` prefix, which
--- the course script reads to write the durations of the pages.
--- @type table<integer, string>
local DURATION_LABELS = { 'duration-minutes', 'duration-hours', 'duration-hours-minutes' }

--- Resolve every label from the `language` files and overrides.
--- A missing value gives an empty string.
--- @return table<string, string> The label text by key
function M.resolve_labels()
  local language = quarto.doc.language or {}
  local labels = {}
  for _, key in ipairs(LABELS) do
    local value = language['atelier-' .. key]
    labels[key] = type(value) == 'string' and value or ''
  end
  for _, key in ipairs(DURATION_LABELS) do
    labels[key] = ctx.label('kit-' .. key)
  end
  return labels
end

--- Read the `extensions.atelier` table of a metadata table.
--- @param meta table The metadata
--- @return table The options, empty when unset
function M.read_options(meta)
  local options = meta_mod.get_extension_config(meta, 'atelier')
  if type(options) ~= 'table' then
    return {}
  end
  return options
end

--- Log the warning for a duration that does not parse.
--- @param subject string What holds the duration, such as an option or an attribute
--- @param text string The duration text
--- @param source string The file the duration comes from
--- @return nil
local function warn_duration(subject, text, source)
  ctx.warn(subject .. " '" .. text .. "' in " .. source ..
    " is not a duration such as '25 min' or '1 h 30 min'. Ignoring it."
  )
end

--- Read the duration option of a metadata table.
--- A duration that does not parse logs a warning naming the source file,
--- unless `quiet` is true.
--- @param meta table The metadata
--- @param source string The file the metadata comes from
--- @param quiet boolean|nil True to log no warning
--- @return integer|nil The minutes, or nil when unset or invalid
function M.read_duration(meta, source, quiet)
  local value = M.read_options(meta).duration
  if value == nil then
    return nil
  end
  local text = pandoc.utils.stringify(value)
  local minutes = workshop.parse_duration(text)
  if minutes == nil and not quiet then
    warn_duration('extensions.atelier.duration', text, source)
  end
  return minutes
end

--- Read the mode option, falling back to documentation with a warning.
--- @param meta table The metadata
--- @param source string The input file, for the warning
--- @param quiet boolean|nil True to log no warning
--- @return string The mode
function M.read_mode(meta, source, quiet)
  local value = M.read_options(meta).mode
  if value == nil then
    return MODE_DOCUMENTATION
  end
  local text = workshop.strip_rewrite(pandoc.utils.stringify(value))
  if text == MODE_DOCUMENTATION or text == M.MODE_WORKSHOP then
    return text
  end
  if not quiet then
    ctx.warn('extensions.atelier.mode must be documentation or workshop, but was \'' .. text ..
      '\' in ' .. source .. '. Using documentation.'
    )
  end
  return MODE_DOCUMENTATION
end

--- Read the page model: what every writer needs to know about the page.
--- @param meta table The document metadata
--- @return { mode: string, duration: integer|nil, labels: table<string, string>, options: table, source: string } The model
function M.page(meta)
  local source = quarto.doc.input_file or ''
  local mode = M.read_mode(meta, source)
  return {
    options = M.read_options(meta),
    mode = mode,
    duration = mode == M.MODE_WORKSHOP and M.read_duration(meta, source) or nil,
    labels = M.resolve_labels(),
    source = source,
  }
end

--- Count the authors of a page, as Quarto does for the author label.
--- @param meta table The document metadata
--- @return integer The number of authors
local function count_authors(meta)
  local authors = meta['by-author'] or meta.author
  if authors == nil then
    return 0
  end
  if pandoc.utils.type(authors) == 'List' then
    return #authors
  end
  return 1
end

--- Set the title-block labels of a workshop page.
--- Quarto fills `meta.labels` from the `language` keys before this filter runs.
--- A label that the page sets with `author-title`, `published-title`, or
--- `modified-title` stays as it is.
--- @param meta table The document metadata
--- @param labels table<string, string> The resolved Atelier labels
--- @return nil
function M.apply_title_labels(meta, labels)
  local values = meta.labels or {}
  if meta['author-title'] == nil then
    local key = count_authors(meta) == 1 and 'workshop-author-single' or 'workshop-author-plural'
    values.authors = pandoc.Inlines(labels[key])
  end
  if meta['published-title'] == nil then
    values.published = pandoc.Inlines(labels['workshop-published'])
  end
  if meta['modified-title'] == nil then
    values.modified = pandoc.Inlines(labels['workshop-modified'])
  end
  meta.labels = values
end

--- Normalise a path: forward slashes, no `.` parts, and `..` parts folded.
--- A leading `/` marks a path from the project root and is dropped.
--- @param path string The path
--- @return string The normalised path
local function normalise_path(path)
  local parts = {}
  for part in path:gsub('\\', '/'):gmatch('[^/]+') do
    if part == '..' and #parts > 0 and parts[#parts] ~= '..' then
      table.remove(parts)
    elseif part ~= '.' then
      parts[#parts + 1] = part
    end
  end
  return table.concat(parts, '/')
end

--- The input file, relative to the project folder, with forward slashes.
--- @return string The relative path, or the input file when it is outside the project
local function project_relative_input()
  local input = normalise_path(quarto.doc.input_file or '')
  local directory = quarto.project.directory
  if directory == nil then
    return input
  end
  directory = normalise_path(directory):gsub('/$', '') .. '/'
  if input:sub(1, #directory) == directory then
    return input:sub(#directory + 1)
  end
  return input
end

--- What the render knows about each file, by path.
--- Each entry holds `exists`, `read` (true once the front matter is read), and `meta`.
--- @type table<string, { exists: boolean, read: boolean, meta: table|nil }>
local files = {}

--- Tell if a file exists.
--- @param path string The file path
--- @return boolean True when the file opens
local function file_exists(path)
  local entry = files[path]
  if entry == nil then
    local file = io.open(path, 'r')
    entry = { exists = file ~= nil, read = false }
    if file ~= nil then
      file:close()
    end
    files[path] = entry
  end
  return entry.exists
end

--- Resolve a sidebar path to a project path.
--- Quarto rewrites the paths of existing files relative to the page, so the
--- path is joined to the folder of the page. A path that does not exist that
--- way is already relative to the project, as Quarto leaves missing files
--- alone. A leading `/` marks a path from the project root.
--- @param path string The path as the metadata holds it
--- @param base string The folder of the page, relative to the project
--- @return string The project path
local function resolve_path(path, base)
  if path:sub(1, 1) == '/' then
    return normalise_path(path)
  end
  local joined = normalise_path(base .. '/' .. path)
  if not file_exists((quarto.project.directory or '.') .. '/' .. joined) then
    return normalise_path(path)
  end
  return joined
end

--- Tell if a sidebar path is a URL with a scheme, such as `https://example.org`.
--- @param path string The path
--- @return boolean True when the path is a URL
local function is_url(path)
  return path:match('^%a[%w+.-]*:') ~= nil
end

--- Add a sidebar path to a list, unless it is a URL or holds a `*`.
--- @param path string The path as the metadata holds it
--- @param base string The folder of the page, relative to the project
--- @param paths string[] The list that receives the path
--- @return nil
local function add_path(path, base, paths)
  if not path:find('*', 1, true) and not is_url(path) then
    paths[#paths + 1] = resolve_path(path, base)
  end
end

--- Collect the file paths of a sidebar `contents` tree, in order.
--- An item is a path string, a map with `href` or its alias `file`, or a map
--- with `section` and `contents`. An item with `auto`, a `*`, or a URL is
--- skipped.
--- @param contents table The contents list
--- @param base string The folder of the page, relative to the project
--- @param paths string[] The list that receives the paths
--- @return string[] The paths
local function collect_paths(contents, base, paths)
  for _, item in ipairs(contents) do
    local kind = pandoc.utils.type(item)
    if kind == 'Inlines' or kind == 'string' or kind == 'Blocks' then
      add_path(pandoc.utils.stringify(item), base, paths)
    elseif type(item) == 'table' and item.auto == nil then
      local href = item.href or item.file
      if href ~= nil then
        add_path(pandoc.utils.stringify(href), base, paths)
      end
      if type(item.contents) == 'table' then
        collect_paths(item.contents, base, paths)
      end
    end
  end
  return paths
end

--- Find the first sidebar in `extensions.atelier.sidebars` that lists the page.
--- @param options table The `extensions.atelier` options
--- @param page string The page path relative to the project
--- @return string|nil The sidebar id
--- @return string[]|nil The file paths of that sidebar
local function find_sidebar(options, page)
  if type(options.sidebars) ~= 'table' then
    return nil, nil
  end
  local base = page:match('^(.*)/[^/]*$') or ''
  for _, sidebar in ipairs(options.sidebars) do
    if type(sidebar) == 'table' and type(sidebar.contents) == 'table' then
      local paths = collect_paths(sidebar.contents, base, {})
      for _, path in ipairs(paths) do
        if path == page then
          return workshop.strip_rewrite(pandoc.utils.stringify(sidebar.id or '')), paths
        end
      end
    end
  end
  return nil, nil
end

--- Read the YAML text of the front matter of an open file.
--- The read stops at the closing `---`.
--- @param file file* The open file
--- @return string|nil The YAML text, or nil when the file has no front matter
local function read_yaml(file)
  local first = file:read('l')
  if first == nil or first:gsub('\r$', '') ~= '---' then
    return nil
  end
  local lines = {}
  for raw in file:lines() do
    local line = raw:gsub('\r$', '')
    if line:match('^%-%-%-[ \t]*$') then
      return table.concat(lines, '\n')
    end
    lines[#lines + 1] = line
  end
  return nil
end

--- Read the front matter of a page file as metadata, once per render.
--- The YAML is parsed only when it mentions `duration`.
--- A front matter that pandoc cannot read logs one warning and gives no metadata.
--- @param path string The file path
--- @param report boolean True to log the warning when the front matter cannot be read
--- @return table|nil The metadata, or nil when the file has no front matter or it cannot be read
--- @return boolean True when the file exists
local function read_front_matter(path, report)
  local entry = files[path]
  if entry ~= nil and (entry.read or not entry.exists) then
    return entry.meta, entry.exists
  end
  local file = io.open(path, 'r')
  if file == nil then
    files[path] = { exists = false, read = true }
    return nil, false
  end
  local yaml = read_yaml(file)
  file:close()
  local meta = nil
  if yaml ~= nil then
    if yaml:find('duration', 1, true) then
      local ok, document = pcall(pandoc.read, '---\n' .. yaml .. '\n---\n', 'markdown')
      if ok then
        meta = document.meta
      elseif report then
        ctx.warn(path .. ': its front matter could not be read; its duration is ignored. ' ..
          'Correct the YAML of that file.'
        )
      end
    else
      meta = pandoc.Meta({})
    end
  end
  files[path] = { exists = true, read = true, meta = meta }
  return meta, true
end

--- Tell whether the extension of a page is in a set of extensions.
--- The letter case of the extension has no effect, so `.Rmd` and `.rmd` match.
--- @param path string The page path
--- @param extensions table<string, boolean> The set, such as `FRONT_MATTER_EXTENSIONS`
--- @return boolean True when the extension of the page is in the set
local function has_extension(path, extensions)
  local extension = path:match('%.(%w+)$')
  return extension ~= nil and extensions[extension:lower()] == true
end

--- Find the page of a sidebar that logs the warnings for the whole sidebar.
--- Each page renders on its own, so one page must log each problem. It is the
--- first page that exists and that Quarto renders through this filter, because
--- only such a page can be in workshop mode and read the sidebar.
--- @param paths string[] The page paths relative to the project
--- @param directory string The project folder
--- @return string|nil The path of that page, or nil when there is none
local function reporting_page(paths, directory)
  for _, path in ipairs(paths) do
    if has_extension(path, RENDERED_EXTENSIONS) and file_exists(directory .. '/' .. path) then
      return path
    end
  end
  return nil
end

--- Read the duration of each page of a sidebar.
--- Each page of the sidebar reads all the durations, so each problem must log
--- one warning only. The render of a page warns for its own duration. The
--- render of the page that `reporting_page` gives warns for the files that do
--- not exist.
--- @param paths string[] The page paths relative to the project
--- @param page string The page path relative to the project
--- @return table<string, integer> The minutes by output path
local function read_durations(paths, page)
  local durations = {}
  local directory = quarto.project.directory or '.'
  local first = reporting_page(paths, directory)
  for _, path in ipairs(paths) do
    if has_extension(path, FRONT_MATTER_EXTENSIONS) then
      local meta, exists = read_front_matter(directory .. '/' .. path, page == first)
      if not exists then
        if page == first then
          ctx.warn('extensions.atelier.sidebars lists ' .. path .. ', but that file does not exist. ' ..
            'Correct the path or remove the entry from the sidebar.'
          )
        end
      elseif meta ~= nil then
        local minutes = M.read_duration(meta, path, true)
        if minutes ~= nil then
          durations[path:gsub('%.%w+$', '.html')] = minutes
        end
      end
    end
  end
  return durations
end

--- Log the warning for a listed sidebar that has no id.
--- Each page of the sidebar finds the same problem, so only the page that
--- `reporting_page` gives warns.
--- @param source string The input file, for the warning
--- @param paths string[] The page paths of the sidebar
--- @param page string The page path relative to the project
--- @return nil
local function warn_sidebar_without_id(source, paths, page)
  if page ~= reporting_page(paths, quarto.project.directory or '.') then
    return nil
  end
  ctx.warn(source .. ' is listed in a sidebar of extensions.atelier.sidebars that has no id, ' ..
    'so its progress is not stored. Give its website.sidebar entry an id, ' ..
    'for example `id: course`, so progress can be stored.'
  )
end

--- Read the course model of a workshop page: the sidebar of
--- `extensions.atelier.sidebars` that lists the page, and the durations of
--- the pages of that sidebar. Logs the warnings of the sidebar list.
--- A page that no listed sidebar holds, such as `404.qmd`, gets no sidebar
--- data and shows no course.
--- @param model table The page model of `M.page`
--- @return { listed: boolean, sidebar: string|nil, durations: table<string, integer>|nil } The course
function M.course(model)
  local options, source = model.options, model.source
  local page = project_relative_input()
  if type(options.sidebars) ~= 'table' or next(options.sidebars) == nil then
    ctx.warn(source .. ' is in workshop mode, but extensions.atelier.sidebars lists no sidebar, so no page shows the course. ' ..
      'Add a YAML anchor to the website.sidebar entry of the workshop and list the alias in extensions.atelier.sidebars.'
    )
  end
  local course = { listed = false }
  local sidebar, paths = find_sidebar(options, page)
  if sidebar ~= nil then
    course.listed = true
    if sidebar == '' then
      warn_sidebar_without_id(source, paths, page)
    else
      course.sidebar = sidebar
    end
    local durations = read_durations(paths, page)
    if next(durations) ~= nil then
      course.durations = durations
    end
  end
  return course
end

--- The Bootstrap Icons name of the head icon of each workshop block kind,
--- which `icons.lua` draws in the deck and in Typst. The answer has no icon.
--- @type table<string, string>
M.ICONS = {
  objectives = 'bullseye',
  prerequisites = 'list-check',
  checkpoint = 'flag',
  exercise = 'pencil-square',
}

return M
