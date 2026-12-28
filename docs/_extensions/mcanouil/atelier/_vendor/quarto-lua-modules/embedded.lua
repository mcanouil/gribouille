--- MC Embedded - Load a filter that an extension bundles, unless the page runs the project's own copy
--- @module "embedded"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil

local M = {}

-- ============================================================================
-- EMBEDDED FILTERS
-- ============================================================================

-- A format extension can bundle other extensions under its own `_extensions/`
-- and name them in its format filters. Quarto adds the filters of a page to
-- the format filters, so a project that keeps its own copy of a bundled
-- extension, and names it, runs both copies. A format names a small wrapper in
-- place of each bundled extension, and the wrapper calls `load`, so only the
-- project copy runs.
--
-- `quarto.utils.resolve_path` answers relative to the script on top of an
-- internal Quarto stack, at load time and when a handler runs. The bundled
-- entry is loaded from the wrapper, so `load` puts the entry on that stack
-- with `_quarto.withScriptFile`, which is internal to Quarto, for the load and
-- for every handler call. Quarto 2 has no such function for its filters. There,
-- `load` makes the paths of the bundled entry absolute instead.
--
-- The module skips the bundled filter only when the page runs a filter from
-- the project copy, which it reads from Quarto's internal
-- `param('quarto-filters')`. A copy that the page does not name leaves the
-- bundled filter on. Quarto 2 gives that parameter only to the filters after
-- `quarto` in Typst. For the others, the module reads the `filters` metadata.
-- Without either, a project copy alone skips the bundled filter.
--
-- Only filters go through `load`. Quarto adds a Reveal.js plugin that the page
-- names to the plugins of the format, and loads the shortcodes of every
-- project extension, so a project copy can run its plugin or its shortcodes
-- with the bundled filter. The `plugin` and `shortcode` options warn when that
-- happens, and tell the author to name the copy in both lists.
--
-- A project copy runs where the page lists it, not where the format lists
-- the bundled filter. The `before` option names the filters that the bundled
-- filter must run before, and `load` warns when the copy runs after one.

local MANIFESTS = { '_extension.yml', '_extension.yaml' }

--- Tell whether a directory holds an extension manifest.
--- @param dir string
--- @return boolean
local function has_manifest(dir)
  for _, manifest in ipairs(MANIFESTS) do
    local handle = io.open(pandoc.path.join({ dir, manifest }), 'r')
    if handle ~= nil then
      handle:close()
      return true
    end
  end
  return false
end

--- List the entries of a directory, or none when it cannot be read.
--- @param dir string
--- @return table<integer, string>
local function entries(dir)
  local listed, names = pcall(pandoc.system.list_directory, dir)
  if not listed then
    return {}
  end
  table.sort(names)
  return names
end

--- Tell whether a directory lists an entry with exactly this name.
--- The comparison is exact, so it holds on a file system that ignores case.
--- @param dir string
--- @param name string
--- @return boolean
local function lists(dir, name)
  for _, entry in ipairs(entries(dir)) do
    if entry == name then
      return true
    end
  end
  return false
end

--- Find a copy of an extension in one `_extensions/` folder.
--- Looks for `<name>/` and `<owner>/<name>/`, with any owner.
--- @param extensions string The `_extensions/` folder
--- @param name string The extension name, such as `veil`
--- @return string|nil The directory of the copy, or nil when there is none
local function find_copy_in(extensions, name)
  local candidates = {}
  if lists(extensions, name) then
    candidates[1] = pandoc.path.join({ extensions, name })
  end
  for _, owner in ipairs(entries(extensions)) do
    local owner_dir = pandoc.path.join({ extensions, owner })
    if lists(owner_dir, name) then
      candidates[#candidates + 1] = pandoc.path.join({ owner_dir, name })
    end
  end
  for _, dir in ipairs(candidates) do
    if has_manifest(dir) then
      return dir
    end
  end
  return nil
end

--- Normalise a directory and drop a trailing separator, except at a root
--- such as `/` or `C:\\`.
--- @param dir string
--- @return string
local function directory(dir)
  dir = pandoc.path.normalize(dir)
  local trimmed = dir:gsub('[/\\]+$', '')
  if trimmed == '' or trimmed:match('^%a:$') then
    return dir
  end
  return trimmed
end

--- Tell whether a path is a directory or lies inside it.
--- Paths are compared by whole components, so `/a/proj` does not hold
--- `/a/project`.
--- @param path string
--- @param dir string
--- @return boolean
local function inside(path, dir)
  path = pandoc.path.normalize(path)
  dir = directory(dir)
  if dir:sub(-1) == pandoc.path.separator then
    return path:sub(1, #dir) == dir
  end
  return path == dir or path:sub(1, #dir + 1) == dir .. pandoc.path.separator
end

--- The folders whose `_extensions/` Quarto reads for the input file.
--- From the folder of the input file up to the project directory, as Quarto
--- resolves extensions. Outside a project, only the folder of the input file.
--- @return table<integer, string>
local function search_roots()
  local root = quarto.project and quarto.project.directory
  local input = quarto.doc and quarto.doc.input_file
  if input == nil then
    return { root }
  end
  local dir = pandoc.path.normalize(pandoc.path.directory(input))
  if root == nil then
    return { dir }
  end
  root = directory(root)
  local roots = {}
  while dir ~= root and inside(dir, root) do
    roots[#roots + 1] = dir
    local parent = pandoc.path.directory(dir)
    if parent == dir then
      break
    end
    dir = parent
  end
  roots[#roots + 1] = root
  return roots
end

--- Find the project's own copy of an extension.
--- A copy bundled inside another extension is deeper than the folders this
--- looks in, so it never matches.
--- @param name string The extension name, such as `veil`
--- @return string|nil The directory of the copy, or nil when there is none
local function find_project_copy(name)
  for _, root in ipairs(search_roots()) do
    local copy = find_copy_in(pandoc.path.join({ root, '_extensions' }), name)
    if copy ~= nil then
      return copy
    end
  end
  return nil
end

--- The keys of `param('quarto-filters')` that list the filters of the page.
--- @type string[]
local FILTER_KEYS = { 'entryPoints', 'beforeQuartoFilters', 'afterQuartoFilters' }

--- The filter list of the page, from Quarto's internal `param('quarto-filters')`.
--- @return table|nil The list, or nil when Quarto gives none or gives an unknown shape
local function filter_list()
  if type(_G.param) ~= 'function' then
    return nil
  end
  local read, listed = pcall(_G.param, 'quarto-filters')
  if not read or type(listed) ~= 'table' then
    return nil
  end
  for _, key in ipairs(FILTER_KEYS) do
    if type(listed[key]) == 'table' then
      return listed
    end
  end
  return nil
end

--- Tell whether Quarto 2 runs the filter, from `quarto.version`.
--- Quarto 1 development builds report 99.9.9, so 99 and above is Quarto 1.
--- For Typst, Quarto 2 runs the filters after `quarto` inside Pandoc, where the
--- version is 0.
--- Engine status: none.
--- @return boolean is_quarto2 False for Quarto 1, and when the version is missing
local function is_quarto2()
  local version = quarto.version
  return version ~= nil and (version < '1' or (version >= '2' and version < '99'))
end

--- The text of one entry of the `filters` metadata: a name or a path.
--- An entry is text, or a table with a `path` and a stage.
--- @param entry any
--- @return string
local function filter_text(entry)
  if type(entry) == 'table' and entry.path ~= nil then
    entry = entry.path
  end
  return (pandoc.utils.stringify(entry):gsub('\\', '/'))
end

--- Remove each `folder/..` pair from a path.
--- @param path string
--- @return string
local function without_parents(path)
  local count
  path = pandoc.path.normalize(path):gsub('\\', '/')
  repeat
    path, count = path:gsub('[^/]+/%.%./', '', 1)
  until count == 0
  return path
end

--- Find the file that a path in the `filters` metadata names.
--- The path starts from the folder of the file that holds it, and the metadata
--- does not say which file that is. So this tries each folder from the page up
--- to the project directory. A path that starts with `/` can also start from
--- the project directory.
--- @param text string
--- @param roots table<integer, string> The folders to try
--- @return string|nil The path of a file that exists, or nil when there is none
local function filter_file(text, roots)
  local candidates = { text }
  if text:sub(1, 1) == '/' then
    candidates[2] = roots[#roots] and roots[#roots] .. text
  elseif pandoc.path.is_relative(text) then
    candidates = {}
    for index, root in ipairs(roots) do
      candidates[index] = without_parents(root .. '/' .. text)
    end
  end
  for _, candidate in ipairs(candidates) do
    local handle = io.open(candidate, 'r')
    if handle ~= nil then
      handle:close()
      return candidate
    end
  end
  return nil
end

--- Tell whether the `filters` metadata names the project copy of an extension.
--- The metadata holds the filters of the page, the project and the format, as
--- they are written: `veil`, `owner/veil`, or a path.
--- @param dir string The directory of the project copy
--- @param name string The extension name
--- @return boolean|nil True or false, or nil when the metadata cannot tell
local function metadata_names(dir, name)
  local get = quarto.metadata and quarto.metadata.get
  local listed = get and get('filters')
  if type(listed) ~= 'table' then
    return nil
  end
  local roots = search_roots()
  local unknown = false
  for _, entry in ipairs(listed) do
    local text = filter_text(entry)
    if text == name or text:match('^[^/]+/([^/]+)$') == name then
      return true
    end
    local file = filter_file(text, roots)
    if file ~= nil and inside(file, dir) then
      return true
    end
    if file == nil and ('/' .. text):find('/' .. name .. '/', 1, true) then
      unknown = true
    end
  end
  if unknown then
    return nil
  end
  return false
end

--- Find a copy of an extension in the filter list, for a filter that has no
--- project directory to search.
--- Engine status: undecided (q2).
--- Reason: for Typst, q2 runs the filters after `quarto` without `quarto.project.directory`, and `quarto.doc.input_file` is not the page.
--- Upstream: not filed
--- Remove when: q2 gives those filters the project directory and the input file.
--- @param name string The extension name
--- @param file string The absolute path of the bundled entry
--- @return string|nil The directory of the copy, or nil when the list names none
local function find_listed_copy(name, file)
  local listed = is_quarto2() and filter_list()
  if not listed or type(listed.entryPoints) ~= 'table' then
    return nil
  end
  local bundled = without_parents(pandoc.path.directory(file))
  for _, filter in ipairs(listed.entryPoints) do
    local path = type(filter) == 'table' and filter.path
    local dir = type(path) == 'string' and without_parents(pandoc.path.directory(path))
    if dir and dir ~= bundled and pandoc.path.filename(dir) == name and has_manifest(dir) then
      return dir
    end
  end
  return nil
end

--- Tell whether the page runs a filter from a directory.
--- Engine status: undecided (q2).
--- Reason: q2 gives the filter list of Quarto 1 only to the filters after `quarto` in Typst. For the others, the public `filters` metadata holds the names as the author wrote them.
--- Upstream: not filed
--- Remove when: both engines give filters a public list of the resolved filters of the page.
--- @param dir string The directory of the project copy
--- @param name string The extension name
--- @return boolean|nil True or false, or nil when Quarto does not tell
local function page_runs_from(dir, name)
  local listed = filter_list()
  if listed == nil then
    if is_quarto2() then
      return metadata_names(dir, name)
    end
    return nil
  end
  for _, key in ipairs(FILTER_KEYS) do
    for _, filter in ipairs(listed[key] or {}) do
      local path = type(filter) == 'table' and filter.path or filter
      if type(path) == 'string' and inside(path, dir) then
        return true
      end
    end
  end
  return false
end

--- The stages where Quarto runs the filters of a page, in the order they run.
--- @type table<string, integer>
local STAGE_ORDER = {
  ['pre-ast'] = 1, ['post-ast'] = 2, ['pre-quarto'] = 3, ['post-quarto'] = 4,
  ['pre-render'] = 5, ['post-render'] = 6, ['pre-finalize'] = 7, ['post-finalize'] = 8,
}

--- Tell whether one place in the filter list runs before another.
--- @param a table `{ stage = integer, index = integer }`
--- @param b table `{ stage = integer, index = integer }`
--- @return boolean
local function runs_earlier(a, b)
  return a.stage < b.stage or (a.stage == b.stage and a.index < b.index)
end

--- Find a filter from `names` that runs before the entry of the project copy.
--- The copy entry is the one with the file name of the bundled entry, or the
--- first entry of the copy when none has that name.
--- A filter matches a name when its file is `<name>.lua`.
--- @param dir string The directory of the project copy
--- @param file string The absolute path of the bundled entry
--- @param names string[] The names of the filters that the bundled filter runs before
--- @return string|nil The first name that runs before the copy entry
local function runs_before_copy(dir, file, names)
  local listed = filter_list()
  if listed == nil or type(listed.entryPoints) ~= 'table' then
    return nil
  end
  local entry_name = pandoc.path.filename(file)
  local first_of = {}
  local named_copy, first_copy
  for index, filter in ipairs(listed.entryPoints) do
    local stage = type(filter) == 'table' and STAGE_ORDER[filter.at]
    local path = type(filter) == 'table' and filter.path
    if stage and type(path) == 'string' then
      local at = { stage = stage, index = index }
      local filename = pandoc.path.filename(path)
      if inside(path, dir) then
        if filename == entry_name and (named_copy == nil or runs_earlier(at, named_copy)) then
          named_copy = at
        end
        if first_copy == nil or runs_earlier(at, first_copy) then
          first_copy = at
        end
      end
      if first_of[filename] == nil or runs_earlier(at, first_of[filename]) then
        first_of[filename] = at
      end
    end
  end
  local copy_at = named_copy or first_copy
  if copy_at == nil then
    return nil
  end
  for _, name in ipairs(names) do
    local at = first_of[name .. '.lua']
    if at ~= nil and runs_earlier(at, copy_at) then
      return name
    end
  end
  return nil
end

--- Tell whether one entry of `revealjs-plugins` names a copy of an extension.
--- A page entry is a name such as `veil` or `owner/veil`, or a path that ends
--- with the folder of the copy. The plugins that a format gives are already
--- resolved to tables, so they never match.
--- @param entry any One entry of `revealjs-plugins`
--- @param name string The extension name, such as `veil`
--- @return boolean
local function names_plugin(entry, name)
  local kind = pandoc.utils.type(entry)
  if kind ~= 'string' and kind ~= 'Inlines' then
    return false
  end
  local text = pandoc.utils.stringify(entry):gsub('\\', '/'):gsub('/+$', '')
  return text == name or text:sub(-#name - 1) == '/' .. name
end

--- Tell whether `revealjs-plugins` in the page metadata names the copy.
--- The value is a list of entries, or a single entry.
--- @param meta table The page metadata
--- @param name string The extension name
--- @return boolean
local function page_names_plugin(meta, name)
  local plugins = meta['revealjs-plugins']
  if names_plugin(plugins, name) then
    return true
  end
  if pandoc.utils.type(plugins) ~= 'List' and pandoc.utils.type(plugins) ~= 'table' then
    return false
  end
  for _, plugin in ipairs(plugins) do
    if names_plugin(plugin, name) then
      return true
    end
  end
  return false
end

--- A filter that warns when the page names a project copy in only one of
--- `filters` and `revealjs-plugins`, so the Lua of one copy would run with
--- the Reveal.js plugin of the other.
--- @param name string The extension name
--- @param copy string The directory of the project copy
--- @param in_filters boolean Whether the page names the copy in `filters`
--- @return table
local function plugin_check(name, copy, in_filters)
  return {
    Meta = function(meta)
      local doc = quarto.doc
      if doc ~= nil and type(doc.is_format) == 'function' and not doc.is_format('revealjs') then
        return nil
      end
      if in_filters ~= page_names_plugin(meta, name) then
        local named = in_filters and '`filters`' or '`revealjs-plugins`'
        local missing = in_filters and '`revealjs-plugins`' or '`filters`'
        quarto.log.warning('[embedded] ' .. name .. ': the page names the project copy at ' .. copy ..
          ' in ' .. named .. ' but not in ' .. missing ..
          ', so the deck mixes the Lua filter and the Reveal.js plugin of two copies. Name the copy in both lists.')
      end
    end,
  }
end

--- The fields of an HTML dependency that list files.
--- @type string[]
local DEPENDENCY_FILES = { 'stylesheets', 'scripts', 'resources' }

--- Copy an HTML dependency, with each file path made absolute.
--- An entry is a path, or a table with a `path`.
--- @param dep table The dependency, as `quarto.doc.add_html_dependency` takes it
--- @param absolute fun(path: string): string
--- @return table
local function absolute_dependency(dep, absolute)
  local resolved = {}
  for key, value in pairs(dep) do
    resolved[key] = value
  end
  for _, field in ipairs(DEPENDENCY_FILES) do
    if type(dep[field]) == 'table' then
      resolved[field] = {}
      for index, entry in ipairs(dep[field]) do
        if type(entry) == 'string' then
          entry = absolute(entry)
        elseif type(entry) == 'table' and type(entry.path) == 'string' then
          local copy = {}
          for key, value in pairs(entry) do
            copy[key] = value
          end
          copy.path = absolute(entry.path)
          entry = copy
        end
        resolved[field][index] = entry
      end
    end
  end
  return resolved
end

--- Call a function while the Quarto functions that take a path start from the
--- folder of a file: `resolve_path`, `include_file` and `add_html_dependency`.
--- The original functions come back after the call, because the wrapper also
--- uses them. After an error they do not, because the error stops the render.
--- Engine status: by design (q2).
--- Reason: q2 takes the script directory from the filter that the page names, and loading another file never changes it.
--- Upstream: https://github.com/quarto-dev/q2/blob/84d1e0d76/crates/pampa/src/lua/quarto_api.rs#L383-L399
--- @param file string
--- @param fn function
--- @param element any The element that Pandoc gives to a handler
--- @return any ...
local function with_paths_from(file, fn, element)
  local utils, doc = quarto.utils, quarto.doc
  local resolve_path = utils.resolve_path
  local include_file = doc.include_file
  local add_html_dependency = doc.add_html_dependency
  local dir = pandoc.path.directory(file)

  local function absolute(path)
    if pandoc.path.is_relative(path) then
      path = pandoc.path.join({ dir, path })
    end
    return resolve_path(path)
  end
  local function include_from(location, path)
    return include_file(location, absolute(path))
  end
  local function add_dependency_from(dep)
    return add_html_dependency(absolute_dependency(dep, absolute))
  end

  -- Quarto also gives each function a camel case name.
  local originals = {}
  for index, route in ipairs({
    { utils, 'resolve_path', absolute },
    { utils, 'resolvePath', absolute },
    { doc, 'include_file', include_from },
    { doc, 'includeFile', include_from },
    { doc, 'add_html_dependency', add_dependency_from },
    { doc, 'addHtmlDependency', add_dependency_from },
  }) do
    local api, key, replacement = table.unpack(route)
    originals[index] = { api, key, api[key] }
    if api[key] ~= nil then
      api[key] = replacement
    end
  end
  local results = table.pack(fn(element))
  for _, original in ipairs(originals) do
    original[1][original[2]] = original[3]
  end
  return table.unpack(results, 1, results.n)
end

--- Call a function with a file as the current script, so its relative paths
--- start from its own folder.
--- `withScriptFile` keeps only the first value of its callback, so the values
--- are packed and unpacked to keep a second value such as `false`.
--- Engine status: undecided (Quarto 1).
--- Reason: Quarto 1 has no public function that runs code with another file as the current script, so this uses an internal one.
--- Upstream: not filed
--- Remove when: Quarto 1 gives filters a public way to run a file with its own script directory.
--- @param file string
--- @param fn function
--- @param element any The element that Pandoc gives to a handler
--- @return any ...
local function with_script(file, fn, element)
  if is_quarto2() then
    return with_paths_from(file, fn, element)
  end
  local results = _quarto.withScriptFile(file, function()
    return table.pack(fn(element))
  end)
  return table.unpack(results, 1, results.n)
end

--- Wrap each handler of a filter so it runs with the entry on the stack.
--- @param file string
--- @param filter table
--- @return table
local function wrap_filter(file, filter)
  local wrapped = {}
  for key, value in pairs(filter) do
    if type(value) == 'function' then
      wrapped[key] = function(element)
        return with_script(file, value, element)
      end
    else
      wrapped[key] = value
    end
  end
  return wrapped
end

--- Load a bundled filter, or skip it when the page runs a filter from the
--- project's own copy. When Quarto does not tell which filters the page names,
--- a project copy alone skips the bundled filter, and Quarto 2 warns.
--- The entry runs in its own environment, with `PANDOC_SCRIPT_FILE` set to
--- its path, as Quarto runs a filter. An entry that returns nothing gives the
--- functions it defines as its filter.
--- With `options.plugin`, for an extension that also gives a Reveal.js plugin,
--- the list ends with a filter that warns when the page names the project
--- copy in only one of `filters` and `revealjs-plugins`.
--- With `options.shortcode`, for an extension that also gives shortcodes,
--- `load` warns when the project has a copy that `filters` does not name:
--- Quarto loads the shortcodes of every project extension, so the shortcodes
--- of the copy would run with the bundled filter.
--- With `options.before`, a list of filter names such as `{ 'code-window' }`
--- that the bundled filter runs before, `load` warns when the project copy
--- runs after one of them. The check reads the `entryPoints` of the filter
--- list, where Quarto puts every filter of the page with its `at:` stage.
--- The `before` check needs the filter list of `param('quarto-filters')`, and
--- the `plugin` check does not run on Quarto 2.
--- With `options.quarto2 = false`, for a bundled filter that does not run on
--- Quarto 2 yet, `load` skips the filter there and warns. Quarto 1 ignores it.
--- Engine status: undecided (Quarto 1).
--- Reason: Quarto 1 adds the filters of a page to the filters of the format, so a bundled filter and the project copy both run.
--- Upstream: not filed
--- Remove when: Quarto runs only the project copy of a bundled extension.
--- @param name string The extension name to look for in the project, such as `veil`
--- @param file string The absolute path of the bundled entry, in a folder named `name`
--- @param options table|nil `{ plugin = boolean, shortcode = boolean, before = string[], quarto2 = boolean }`
--- @return table The list of filters; when skipped, empty or only the plugin check
--- @usage return M.load('veil', quarto.utils.resolve_path('../_extensions/mcanouil/veil/veil.lua'), { plugin = true })
function M.load(name, file, options)
  options = options or {}
  local folder = pandoc.path.filename(pandoc.path.directory(file))
  if folder ~= name then
    error('[embedded] The entry ' .. file .. ' is not in a folder named ' .. name ..
      '. Give the name of the bundled extension that holds the entry.')
  end
  if options.before ~= nil and type(options.before) ~= 'table' then
    error('[embedded] The `before` option of ' .. name .. ' must be a list of filter names, such as' ..
      " { 'code-window' }, but was a " .. type(options.before) .. '.')
  end
  for _, filter_name in ipairs(options.before or {}) do
    if type(filter_name) ~= 'string' or filter_name == '' or filter_name:match('[/\\]')
      or filter_name:lower():match('%.lua$') then
      error('[embedded] The `before` option of ' .. name .. ' must list filter names without `.lua`,' ..
        " such as { 'code-window' }, but has " .. tostring(filter_name) .. '.')
    end
  end
  local copy = find_project_copy(name) or find_listed_copy(name, file)
  local check
  if copy ~= nil then
    local runs = page_runs_from(copy, name)
    -- Engine status: undecided (q2).
    -- Reason: q2 gives the plugins of the format as paths, like those that a page names, so the check would warn when the page names neither.
    -- Upstream: not filed
    -- Remove when: q2 lets a filter tell the plugins of the format from those of the page.
    if runs ~= nil and options.plugin and not is_quarto2() then
      check = plugin_check(name, copy, runs)
    end
    if runs == false and options.shortcode then
      quarto.log.warning('[embedded] ' .. name .. ': the shortcodes of the project copy in ' .. copy ..
        ' replace the bundled ones, but the page does not name the copy in `filters`,' ..
        ' so the bundled filter runs with them. Name the copy in `filters`.')
    end
    if runs == true then
      local earlier = options.before and runs_before_copy(copy, file, options.before)
      if earlier ~= nil then
        quarto.log.warning('[embedded] ' .. name .. ': the page runs the project copy in ' .. copy ..
          ' in place of the bundled filter, but the copy runs after ' .. earlier ..
          ', and the bundled filter runs before it. Remove the copy from `filters` to use the bundled' ..
          ' filter, or give the copy an `at:` stage that runs before ' .. earlier .. '.')
      end
      quarto.log.debug('[embedded] ' .. name .. ' is skipped: the page runs the project copy in ' .. copy .. '.')
      return { check }
    end
    if runs == nil and is_quarto2() then
      quarto.log.warning('[embedded] ' .. name .. ' is skipped: the project has a copy in ' .. copy ..
        ', and `filters` does not show if the page runs it. Name the copy as `' .. name ..
        '` in `filters`, or remove it.')
      return {}
    end
    if runs == nil then
      quarto.log.debug('[embedded] ' .. name .. ' is skipped: this Quarto gives no filter list, so the project copy in ' .. copy .. ' wins.')
      return {}
    end
    quarto.log.debug('[embedded] ' .. name .. ' runs: the page does not name the project copy in ' .. copy .. '.')
  end
  -- Engine status: workaround (q2).
  -- Reason: some bundled filters do not run on q2 yet, and their format must still render there.
  -- Upstream: not filed
  -- Remove when: every filter that a format bundles runs on q2.
  if options.quarto2 == false and is_quarto2() then
    quarto.log.warning('[embedded] ' .. name .. ' is skipped: it does not run on Quarto 2 yet.')
    return { check }
  end
  if not is_quarto2() and (type(_quarto) ~= 'table' or type(_quarto.withScriptFile) ~= 'function') then
    error('[embedded] Could not load ' .. name .. ' from ' .. file ..
      ': this Quarto has no internal `_quarto.withScriptFile`, which the module needs.' ..
      ' Use a Quarto version that has it, or name the bundled filter directly.')
  end
  local env = setmetatable({ PANDOC_SCRIPT_FILE = file }, { __index = _G })
  local result = with_script(file, function()
    local chunk, err = loadfile(file, 'bt', env)
    if chunk == nil then
      error('[embedded] Could not load ' .. name .. ' from ' .. file .. ': ' .. tostring(err))
    end
    return chunk()
  end)
  if result == nil then
    result = { traverse = env.traverse }
    for key, value in pairs(env) do
      if type(value) == 'function' then
        result[key] = value
      end
    end
  end
  if type(result) ~= 'table' then
    error('[embedded] ' .. name .. ' at ' .. file .. ' returned a ' .. type(result) ..
      '. A filter entry must return a filter, a list of filters, or nothing.')
  end
  if result[1] == nil then
    result = { result }
  end
  local filters = {}
  for index, filter in ipairs(result) do
    if type(filter) ~= 'table' then
      error('[embedded] ' .. name .. ' at ' .. file .. ' returned a ' .. type(filter) ..
        ' as filter ' .. index .. '. Each filter in the list must be a table.')
    end
    filters[index] = wrap_filter(file, filter)
  end
  filters[#filters + 1] = check
  return filters
end

return M
