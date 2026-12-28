--- MC Engine - Values that Quarto 1 and Quarto 2 give through different routes
--- @module "engine"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
---
--- Each function returns the same value in Quarto 1 and in Quarto 2 for the
--- same document. It reads `QUARTO_EXECUTE_INFO` first on both engines, so it
--- keeps working when Quarto 2 adds that route. It reads the Quarto version
--- only when the variable is unset.
---
--- Quarto 1 does not set `QUARTO_EXECUTE_INFO` for a page that it takes from
--- the freeze cache. The variable is unset, or names the file of the page
--- rendered before. For such a page, the `project_*` functions read
--- `_quarto.yml` and the `_quarto-<profile>.yml` file of each active profile.
--- They give the reason 'QUARTO_EXECUTE_INFO is unset' only when the project
--- has no `_quarto.yml`.
---
--- The functions under QUARTO 2 ROUTES use the Quarto 1 API when it exists, and
--- a fallback when it does not. A fallback that gives less returns a reason as
--- its last value, so the extension can warn with its own name.
---
--- Each public function has an engine status block, which
--- `scripts/engine-status.sh` lists and checks. In a block, q2 is Quarto 2.
--- The statuses are:
---
--- - `workaround`: a gap or a bug that upstream is expected to fix.
--- - `by design`: the maintainers decided on the difference, so the route is
---   permanent. `Upstream` links to the decision.
--- - `undecided`: no position of the maintainers is known. The code is treated
---   as a workaround.
--- - `none`: the function has no engine branch.
---
--- `Upstream` is `not filed` until an issue exists. `Remove when` gives the
--- condition that makes the route unnecessary.

local M = {}

--- Load a sibling module from the same directory as this file.
--- @param filename string The sibling module filename (e.g., 'string.lua')
--- @return table The loaded module
local function load_sibling(filename)
  local name = filename:gsub('%.lua$', '')
  local source = debug.getinfo(1, 'S').source:sub(2)
  local dir = source:match('(.*[/\\])') or ''
  -- Outside a Quarto filter, which adds a searcher for absolute paths,
  -- `require` reads each dot of a module name as a directory separator, so
  -- it cannot load from a path such as `.worktrees/` or `../`. The module is
  -- kept under the key that `require` uses, so a consumer that requires it
  -- shares the same instance.
  local key = dir .. name
  if package.loaded[key] == nil then
    package.loaded[key] = dofile(dir .. filename)
  end
  return package.loaded[key]
end

local metadata = load_sibling('metadata.lua')
local str = load_sibling('string.lua')

-- ============================================================================
-- PROJECT VALUES
-- ============================================================================

--- Turn a metadata value into a plain string, or nil when it is empty.
--- @param value any A value from the JSON file (a string) or from pandoc.Meta
--- @return string|nil
local function plain_string(value)
  if value == nil then
    return nil
  end
  local text = type(value) == 'string' and value or pandoc.utils.stringify(value)
  if str.is_empty(text) then
    return nil
  end
  return text
end

--- Turn a metadata value into plain Lua: text and numbers into strings, a
--- list into an array, a map into a table, without a metatable. Booleans and
--- strings are returned as they are.
--- @param value any A value from the JSON file or from pandoc.Meta
--- @return any
local function to_plain(value)
  local kind = pandoc.utils.type(value)
  if kind == 'Inlines' or kind == 'Blocks' or kind == 'Inline' or kind == 'Block' then
    return pandoc.utils.stringify(value)
  end
  -- pandoc.Meta has no number type, so Quarto 2 gives a number as text.
  -- The JSON decoder of Quarto 1 gives 20 as the float 20.0.
  if type(value) == 'number' then
    return tostring(math.tointeger(value) or value)
  end
  if type(value) ~= 'table' then
    return value
  end
  local plain = {}
  for key, item in pairs(value) do
    plain[key] = to_plain(item)
  end
  return plain
end

--- Get a value from the `quarto` global by a path of keys.
--- @param ... string The keys, for example 'doc', 'pdf_engine'
--- @return any value The value, or nil when a key on the path is missing
local function quarto_field(...)
  local value = quarto
  for _, key in ipairs({ ... }) do
    if type(value) ~= 'table' then
      return nil
    end
    value = value[key]
  end
  return value
end

--- The reason that the `project_*` functions give in Quarto 1 when
--- `QUARTO_EXECUTE_INFO` gives nothing and the project has no configuration file.
local UNSET_REASON = 'QUARTO_EXECUTE_INFO is unset'

--- Tell whether Quarto 1 runs the filter, from `quarto.version`.
--- Quarto 1 development builds report 99.9.9, so 99 and above is Quarto 1.
--- The engine tests of this module call this function, and each has its own block.
--- Engine status: none.
--- @return boolean is_quarto1 False for Quarto 2, and when the version is missing or below 1
local function is_quarto1()
  local version = quarto and quarto.version
  return version ~= nil and version >= '1' and (version < '2' or version >= '99')
end

--- Tell whether Quarto 2 runs the filter, from `quarto.version`.
--- Not the opposite of `is_quarto1`: both are false when the version is missing.
--- Engine status: none.
--- @return boolean is_quarto2 False for Quarto 1, and when the version is missing
local function is_quarto2()
  return quarto_field('version') ~= nil and not is_quarto1()
end

--- Read a YAML file of the project directory, as `<stem>.yml` or `<stem>.yaml`.
--- Lua filters have no YAML reader, so the file is read as the metadata
--- block of a Markdown document.
--- @param dir string The project directory
--- @param stem string The file name without its extension, for example '_quarto'
--- @return table|nil config The metadata of the file, or nil when neither file exists
local function read_project_yaml(dir, stem)
  for _, extension in ipairs({ '.yml', '.yaml' }) do
    local handle = io.open(pandoc.path.join({ dir, stem .. extension }), 'r')
    if handle ~= nil then
      local text = handle:read('a')
      handle:close()
      if str.is_empty(text) then
        return {}
      end
      return pandoc.read('---\n' .. text .. '\n---\n', 'markdown').meta
    end
  end
  return nil
end

--- Tell whether a metadata value is a map.
--- @param value any A metadata value
--- @return boolean is_map
local function is_map(value)
  local kind = pandoc.utils.type(value)
  return kind == 'table' or kind == 'Meta'
end

--- Merge a profile configuration into the base configuration, as Quarto does:
--- maps are merged key by key, lists are joined, and other values are replaced.
--- @param base any The base value
--- @param overlay any The value of the profile
--- @return any merged
local function merge_config(base, overlay)
  if is_map(base) and is_map(overlay) then
    local merged = {}
    for key, value in pairs(base) do
      merged[key] = value
    end
    for key, value in pairs(overlay) do
      merged[key] = merge_config(merged[key], value)
    end
    return merged
  end
  if pandoc.utils.type(base) == 'List' and pandoc.utils.type(overlay) == 'List' then
    return base .. overlay
  end
  return overlay
end

--- Read the project configuration: `_quarto.yml`, then the
--- `_quarto-<profile>.yml` file of each profile that `QUARTO_PROFILE` names.
--- Engine status: undecided (Quarto 1).
--- Reason: Quarto 1 gives no `QUARTO_EXECUTE_INFO` file for a page from the freeze cache.
--- Upstream: not filed
--- Remove when: Quarto 1 sets `QUARTO_EXECUTE_INFO` for each page from the freeze cache.
--- @return table|nil config The merged configuration, or nil when the
---   project directory is unknown or has no `_quarto.yml`
local function project_config()
  local dir = quarto_field('project', 'directory')
  if str.is_empty(dir) then
    return nil
  end
  local config = read_project_yaml(dir, '_quarto')
  if config == nil then
    return nil
  end
  for profile in (os.getenv('QUARTO_PROFILE') or ''):gmatch('[^,]+') do
    local name = profile:match('^%s*(.-)%s*$')
    local overlay = name ~= '' and read_project_yaml(dir, '_quarto-' .. name) or nil
    if overlay ~= nil then
      config = merge_config(config, overlay)
    end
  end
  return config
end

--- Read the `website` and `book` maps of the project configuration.
--- A website project with no `website` map gets an empty one, as in the file
--- that `QUARTO_EXECUTE_INFO` names.
--- @return table|nil website, table|nil book, string|nil reason `UNSET_REASON` when there is no configuration
local function project_config_maps()
  local config = project_config()
  if config == nil then
    return nil, nil, UNSET_REASON
  end
  local website = config['website']
  local project = config['project']
  local project_type = is_map(project) and plain_string(project['type']) or nil
  if website == nil and project_type == 'website' then
    website = {}
  end
  return website, config['book'], nil
end

--- Read the `website` and `book` maps of the project.
--- Quarto 1 writes them to the file that `QUARTO_EXECUTE_INFO` names.
--- Quarto 2 does not set the variable, and gives them in the document metadata.
--- Quarto 1 gives no file for a page from the freeze cache: the variable is
--- unset, or names the file of another page, which
--- `metadata.get_project_metadata` ignores. The document metadata does not
--- hold the project maps there, so a `website` key in it is page metadata.
--- The maps are read from the project configuration instead.
--- Engine status: undecided (q2).
--- Reason: q2 sets `QUARTO_EXECUTE_INFO` for code cells only (q2#1131), and gives the project maps to filters in the document metadata.
--- Upstream: not filed
--- Remove when: q2 sets `QUARTO_EXECUTE_INFO` for filters.
--- @param meta table|nil The document metadata
--- @return table|nil website, table|nil book, string|nil reason
local function project_maps(meta)
  local format_meta, reason = metadata.get_project_metadata()
  if format_meta ~= nil then
    return format_meta['website'], format_meta['book'], nil
  end
  if reason ~= nil then
    return nil, nil, reason
  end
  if is_quarto1() then
    return project_config_maps()
  end
  if meta == nil then
    return nil, nil, nil
  end
  return meta['website'], meta['book'], nil
end

--- Read one key from `website`, then from `book`.
--- @param meta table|nil The document metadata
--- @param key string The key, for example 'repo-url'
--- @return string|nil value, string|nil reason
local function project_value(meta, key)
  local website, book, reason = project_maps(meta)
  if reason ~= nil then
    return nil, reason
  end
  -- Not ipairs: it would stop at a missing website and never read the book.
  local maps = { website, book }
  for index = 1, 2 do
    local map = maps[index]
    if type(map) == 'table' then
      local value = plain_string(map[key])
      if value ~= nil then
        return value, nil
      end
    end
  end
  return nil, nil
end

--- Get the repository URL of the project: `website.repo-url`, else `book.repo-url`.
--- Engine status: undecided (q2).
--- Reason: q2 sets `QUARTO_EXECUTE_INFO` for code cells only (q2#1131), and gives the project maps to filters in the document metadata.
--- Upstream: not filed
--- Remove when: q2 sets `QUARTO_EXECUTE_INFO` for filters.
--- @param meta table|nil The document metadata, used when Quarto gives no `QUARTO_EXECUTE_INFO`
--- @return string|nil url The URL, or nil when the project sets none
--- @return string|nil reason Why `QUARTO_EXECUTE_INFO` could not be read, as in `metadata.get_project_metadata`,
---   or 'QUARTO_EXECUTE_INFO is unset' in Quarto 1
--- @usage local repo_url = engine.project_repo_url(doc.meta)
function M.project_repo_url(meta)
  return project_value(meta, 'repo-url')
end

--- Get the site URL of the project: `website.site-url`, else `book.site-url`.
--- Engine status: undecided (q2).
--- Reason: q2 sets `QUARTO_EXECUTE_INFO` for code cells only (q2#1131), and gives the project maps to filters in the document metadata.
--- Upstream: not filed
--- Remove when: q2 sets `QUARTO_EXECUTE_INFO` for filters.
--- @param meta table|nil The document metadata, used when Quarto gives no `QUARTO_EXECUTE_INFO`
--- @return string|nil url The URL, or nil when the project sets none
--- @return string|nil reason Why `QUARTO_EXECUTE_INFO` could not be read, as in `metadata.get_project_metadata`,
---   or 'QUARTO_EXECUTE_INFO is unset' in Quarto 1
--- @usage local site_url = engine.project_site_url(doc.meta)
function M.project_site_url(meta)
  return project_value(meta, 'site-url')
end

--- Get the kind of the project: 'book' when it has a `book` map, else 'website' when it has a `website` map.
--- Engine status: undecided (q2).
--- Reason: q2 sets `QUARTO_EXECUTE_INFO` for code cells only (q2#1131), and gives the project maps to filters in the document metadata.
--- Upstream: not filed
--- Remove when: q2 sets `QUARTO_EXECUTE_INFO` for filters.
--- @param meta table|nil The document metadata, used when Quarto gives no `QUARTO_EXECUTE_INFO`
--- @return string|nil kind 'book', 'website', or nil for any other project or a single file
--- @return string|nil reason Why `QUARTO_EXECUTE_INFO` could not be read, as in `metadata.get_project_metadata`,
---   or 'QUARTO_EXECUTE_INFO is unset' in Quarto 1
--- @usage local kind = engine.project_kind(doc.meta) or 'default'
function M.project_kind(meta)
  local website, book, reason = project_maps(meta)
  if reason ~= nil then
    return nil, reason
  end
  if book ~= nil then
    return 'book', nil
  end
  if website ~= nil then
    return 'website', nil
  end
  return nil, nil
end

--- Get the `website` and `book` maps of the project as plain Lua tables.
--- Text values are strings in Quarto 1 and in Quarto 2, so a caller can
--- compare them without `pandoc.utils.stringify`.
--- Engine status: undecided (q2).
--- Reason: q2 sets `QUARTO_EXECUTE_INFO` for code cells only (q2#1131), and gives the project maps to filters in the document metadata.
--- Upstream: not filed
--- Remove when: q2 sets `QUARTO_EXECUTE_INFO` for filters.
--- @param meta table|nil The document metadata, used when Quarto gives no `QUARTO_EXECUTE_INFO`
--- @return table|nil project `{ website = table|nil, book = table|nil }`, or nil with a reason.
---   Outside a project, both maps are nil: test `project.website` or `project.book`, not the table.
--- @return string|nil reason Why `QUARTO_EXECUTE_INFO` could not be read, as in `metadata.get_project_metadata`,
---   or 'QUARTO_EXECUTE_INFO is unset' in Quarto 1
--- @usage local project = engine.project_metadata(doc.meta)
function M.project_metadata(meta)
  local website, book, reason = project_maps(meta)
  if reason ~= nil then
    return nil, reason
  end
  local maps = { website = website, book = book }
  for key, map in pairs(maps) do
    maps[key] = type(map) == 'table' and to_plain(map) or nil
  end
  return maps, nil
end

-- ============================================================================
-- DOCUMENT AND WRITER VALUES
-- ============================================================================

--- Get the directory of the document being rendered.
--- `quarto.doc.input_file` gives it on both engines, so it is read first.
--- `QUARTO_DOCUMENT_PATH` is only a fallback: Quarto 1 does not set it again
--- for a page that it takes from the freeze cache, so it can name the
--- directory of the page rendered before.
--- Engine status: undecided (q2).
--- Reason: q2 sets `QUARTO_DOCUMENT_PATH` for code cells only (q2#1131), so a filter reads `quarto.doc.input_file`.
--- Upstream: not filed
--- Remove when: q2 sets `QUARTO_DOCUMENT_PATH` for filters.
--- @return string|nil dir The directory, or nil when neither route gives one
--- @usage local dir = engine.document_dir()
function M.document_dir()
  local input = quarto and quarto.doc and quarto.doc.input_file
  if not str.is_empty(input) then
    return pandoc.path.directory(input)
  end
  local dir = os.getenv('QUARTO_DOCUMENT_PATH')
  if str.is_empty(dir) then
    return nil
  end
  return dir
end

--- Get the Reveal.js slide level.
--- Quarto 1 gives a number in `PANDOC_WRITER_OPTIONS.slide_level`.
--- Quarto 2 gives a null value there, so the `slide-level` metadata is read next.
--- Engine status: undecided (q2).
--- Reason: q2 gives a filter the default writer options, where `slide_level` is a null value.
--- Upstream: not filed
--- Remove when: q2 gives the slide level of the document in `PANDOC_WRITER_OPTIONS.slide_level`.
--- @param meta table|nil The document metadata
--- @return integer level The slide level, 2 when nothing sets it
--- @usage local level = engine.slide_level(doc.meta)
function M.slide_level(meta)
  local writer = PANDOC_WRITER_OPTIONS and tonumber(PANDOC_WRITER_OPTIONS.slide_level)
  if writer ~= nil then
    return writer
  end
  local value = meta and meta['slide-level']
  local from_meta = value ~= nil and tonumber(type(value) == 'string' and value or pandoc.utils.stringify(value))
  return from_meta or 2
end

-- ============================================================================
-- OUTPUT CHECKS
-- ============================================================================

--- The `FORMAT` values of each output kind, as Quarto 1 defines them in `_format.lua`.
local OUTPUT_FORMATS = {
  html = {
    html = true, html4 = true, html5 = true, epub = true, epub2 = true, epub3 = true,
    s5 = true, dzslides = true, slidy = true, slideous = true, revealjs = true,
  },
  revealjs = { revealjs = true },
  typst = { typst = true },
  docx = { docx = true },
}

--- Check the output format.
--- Quarto 1 has `quarto.format.is_<kind>_output()`, and Quarto 2 does not,
--- so the `FORMAT` test of Quarto 1 is used when the function is missing.
--- Engine status: undecided (q2).
--- Reason: q2 has no `quarto.format`. An early plan of its Lua API lists the table for later.
--- Upstream: not filed
--- Remove when: q2 gives `quarto.format.is_<kind>_output()` to filters.
--- @param kind string One of 'html', 'revealjs', 'typst', 'docx'
--- @return boolean is_kind Whether the output is of that kind
--- @usage if engine.is_output('html') then ... end
function M.is_output(kind)
  local formats = OUTPUT_FORMATS[kind]
  if formats == nil then
    error("engine.is_output: unknown kind '" .. tostring(kind) .. "'; use one of: html, revealjs, typst, docx", 2)
  end
  local check = quarto and quarto.format and quarto.format['is_' .. kind .. '_output']
  if type(check) == 'function' then
    return check() == true
  end
  return formats[FORMAT] == true
end

-- ============================================================================
-- QUARTO 2 ROUTES
-- ============================================================================

--- Tell whether a file or a directory exists.
--- @param path string The path to test
--- @return boolean exists
local function path_exists(path)
  local handle = io.open(path, 'r')
  if handle ~= nil then
    handle:close()
    return true
  end
  return (pcall(pandoc.system.list_directory, path))
end

--- Parse Markdown into blocks.
--- Quarto 1 has `quarto.utils.string_to_blocks`, which also processes Quarto
--- constructs such as shortcodes and callouts. In Quarto 2, `pandoc.read`
--- parses the text. Quarto 2 then processes the constructs in the blocks that a
--- filter returns, but not in the blocks that a shortcode returns. The function
--- cannot tell the two apart, so it gives the reason for both.
--- Engine status: undecided (q2).
--- Reason: q2 has no `quarto.utils.string_to_blocks`. An early plan of its Lua API lists the function for later.
--- Upstream: not filed
--- Remove when: q2 gives `quarto.utils.string_to_blocks` to filters.
--- @param source string The Markdown text
--- @return pandoc.Blocks blocks The parsed blocks
--- @return string|nil reason 'Quarto constructs in the source are not processed by this Quarto'
---   when `quarto.utils.string_to_blocks` is missing
--- @usage local blocks, reason = engine.string_to_blocks(text)
function M.string_to_blocks(source)
  local string_to_blocks = quarto_field('utils', 'string_to_blocks')
  if string_to_blocks ~= nil then
    return string_to_blocks(source), nil
  end
  return pandoc.read(source, 'markdown').blocks, 'Quarto constructs in the source are not processed by this Quarto'
end

--- Give a code block a file name.
--- Quarto 1 wraps the block in `quarto.DecoratedCodeBlock`. Quarto 2 has no
--- such node, and reads the `filename` attribute of the block instead.
--- Engine status: by design (q2).
--- Reason: q2 keeps the decorations of a code block outside the document tree, to avoid the nested custom nodes of Quarto 1.
--- Upstream: https://github.com/quarto-dev/q2/blob/84d1e0d76/crates/quarto-core/src/render.rs#L399-L402
--- @param block pandoc.CodeBlock The code block
--- @param filename string The file name to show
--- @return pandoc.Block block The decorated block, or the same block with `attributes.filename` set
--- @usage return engine.decorated_code_block(block, 'script.py')
function M.decorated_code_block(block, filename)
  local decorated = quarto_field('DecoratedCodeBlock')
  if decorated ~= nil then
    -- The Quarto 1 constructor also returns the data of the custom node.
    return (decorated({ filename = filename, code_block = block }))
  end
  block.attributes.filename = filename
  return block
end

--- Add bundled files to an HTML dependency before it is registered.
--- Quarto 2 keeps only the first registration of a dependency name, so every
--- file must be in the dependency at that first call. It copies each file
--- beside the scripts of the dependency. In Quarto 1 the dependency is not
--- changed: call `engine.add_format_resource` at each use of a file instead.
--- Engine status: undecided (q2).
--- Reason: q2 drops the files of a second registration of a dependency name, and of `attach_to_dependency` in another filter.
--- Upstream: not filed
--- Remove when: q2 adds the files of a later registration, or of another filter, to the dependency.
--- @param dep table The dependency, as given to `engine.add_html_dependency`
--- @param files string[] The file names, relative to the calling script
--- @return table dep The same dependency
--- @return string place 'document' in Quarto 1, where the files go beside the document;
---   'dependency' in Quarto 2, where the files go beside the dependency scripts
--- @usage engine.bundle_resources(dep, { 'ding.mp3' })
function M.bundle_resources(dep, files)
  if is_quarto1() then
    return dep, 'document'
  end
  dep.resources = dep.resources or {}
  for _, file in ipairs(files) do
    table.insert(dep.resources, file)
  end
  return dep, 'dependency'
end

--- Copy a file beside the rendered document.
--- In Quarto 2, `quarto.doc.add_format_resource` copies nothing for HTML and
--- gives the warning Q-16-17: give the file to `engine.bundle_resources`
--- instead. A Quarto 2 without the function does nothing.
--- Engine status: undecided (q2).
--- Reason: q2 uses the file only in a build with LaTeX. For HTML, it warns (Q-16-17) and does not copy the file.
--- Upstream: not filed
--- Remove when: q2 copies the file beside an HTML document.
--- @param file string The file name, relative to the calling script
--- @usage engine.add_format_resource('ding.mp3')
function M.add_format_resource(file)
  local add = quarto_field('doc', 'add_format_resource')
  if add ~= nil then
    add(file)
  end
end

--- Register an HTML dependency.
--- Quarto 2 drops the `head` of a dependency with warning Q-11-1 and gives no
--- sign of it, so the major version decides: in Quarto 2 the `head` is
--- removed and sent through `quarto.doc.include_text('in-header', head)`.
--- The dependency is passed as given: the caller sets the version and
--- registers each name once.
--- Engine status: undecided (q2).
--- Reason: q2 ignores the `head` of a dependency, with the warning Q-11-1 "not yet supported".
--- Upstream: not filed
--- Remove when: q2 adds the `head` of a dependency to the page.
--- @param dep table The dependency, as for `quarto.doc.add_html_dependency`
--- @usage engine.add_html_dependency({ name = 'x', version = version, scripts = { 'x.js' }, head = '<script>...</script>' })
function M.add_html_dependency(dep)
  if not is_quarto1() and dep.head ~= nil then
    local without_head = {}
    for key, value in pairs(dep) do
      without_head[key] = value
    end
    without_head.head = nil
    quarto.doc.include_text('in-header', dep.head)
    dep = without_head
  end
  quarto.doc.add_html_dependency(dep)
end

--- Get the brand API of Quarto 1.
--- Engine status: undecided (q2).
--- Reason: q2 has no `quarto.brand` in a filter before `quarto`, nor in HTML. An early plan of its Lua API lists the table for later.
--- Upstream: not filed
--- Remove when: q2 gives `quarto.brand` to every filter.
--- @return table|nil brand `quarto.brand`, or nil when this Quarto has none
--- @return string|nil reason 'this Quarto exposes no brand to Lua' when there is no brand API
--- @usage local brand, reason = engine.brand()
function M.brand()
  local brand = quarto_field('brand')
  if brand == nil then
    return nil, 'this Quarto exposes no brand to Lua'
  end
  return brand, nil
end

--- Tell whether the document has a brand.
--- A brand comes from the `brand` metadata. In Quarto 1, it also comes from a
--- `_brand.yml` or `_brand.yaml` file or a `_brand/` directory in the project
--- directory.
--- `brand: false` turns the brand off, so it gives false whatever the
--- project has.
--- Engine status: by design (q2).
--- Reason: q2 ignores a `_brand.yml` that no `brand` key names, so that a file alone never changes a render.
--- Upstream: https://github.com/quarto-dev/q2/blob/84d1e0d76/docs/guides/authoring/brand.qmd
--- @param meta table|nil The document metadata
--- @return boolean has_brand
--- @usage if engine.document_has_brand(doc.meta) then ... end
function M.document_has_brand(meta)
  local brand = meta and meta['brand']
  if brand == false then
    return false
  end
  if brand ~= nil then
    return true
  end
  if is_quarto2() then
    return false
  end
  local dir = quarto_field('project', 'directory')
  if str.is_empty(dir) then
    return false
  end
  for _, name in ipairs({ '_brand.yml', '_brand.yaml', '_brand' }) do
    if path_exists(pandoc.path.join({ dir, name })) then
      return true
    end
  end
  return false
end

--- Get the PDF engine of the document.
--- Pass the metadata: without it, Quarto 2 gives `pdflatex` both for a document
--- that sets `pdflatex` and for a document that sets no engine.
--- Engine status: workaround (q2).
--- Reason: q2 gives `pdflatex` when the document sets no engine, but builds the PDF with LuaLaTeX.
--- Upstream: not filed
--- Remove when: `quarto.doc.pdf_engine()` of q2 gives the engine that builds the PDF.
--- @param meta table|nil The document metadata
--- @return string|nil engine The value of `quarto.doc.pdf_engine()`, or `lualatex` when Quarto 2 gives
---   `pdflatex` and `meta` has no `pdf-engine`. Nil when this Quarto has no such function
--- @return string|nil reason 'this Quarto has no quarto.doc.pdf_engine' when the function is missing
--- @usage local pdf_engine, reason = engine.pdf_engine(doc.meta)
function M.pdf_engine(meta)
  local pdf_engine = quarto_field('doc', 'pdf_engine')
  if pdf_engine == nil then
    return nil, 'this Quarto has no quarto.doc.pdf_engine'
  end
  local name = pdf_engine()
  if is_quarto2() and name == 'pdflatex' and meta ~= nil and meta['pdf-engine'] == nil then
    return 'lualatex', nil
  end
  return name, nil
end

--- The `FORMAT` values of a LaTeX document in Quarto 2.
local LATEX_FORMATS = { latex = true, beamer = true, pdf = true }

--- The LaTeX packages that `M.use_latex_package` added to the header itself.
local latex_packages = {}

--- Add a LaTeX package to the document.
--- When `quarto.doc.use_latex_package` is missing, the lines that Quarto 1 writes
--- go in the header: they load the package only if it is not loaded. As in
--- Quarto 1, the first call for a package sets its options, and an output that
--- is not LaTeX does not change.
--- Engine status: undecided (q2).
--- Reason: q2 has no `quarto.doc.use_latex_package`. An early plan of its Lua API lists the function for later. Limit of the route: the document header comes after these lines, so a `\usepackage` there with other options for the same package stops the PDF build.
--- Upstream: not filed
--- Remove when: q2 gives `quarto.doc.use_latex_package` to filters.
--- @param name string The package name
--- @param options string|nil The package options
--- @return boolean used Always true: both engines have a route
--- @return string|nil reason Always nil
--- @usage engine.use_latex_package('xcolor', 'dvipsnames')
function M.use_latex_package(name, options)
  local use = quarto_field('doc', 'use_latex_package')
  if use ~= nil then
    use(name, options)
  elseif LATEX_FORMATS[FORMAT] and not latex_packages[name] then
    latex_packages[name] = true
    local option_list = options and '[' .. options .. ']' or ''
    quarto.doc.include_text('in-header', '\\makeatletter\n\\@ifpackageloaded{' .. name .. '}{}{\\usepackage'
      .. option_list .. '{' .. name .. '}}\n\\makeatother')
  end
  return true, nil
end

--- Get the parts of a version as a list of integers.
--- `pairs` cannot walk a `Version` in Quarto 2, so the parts are read by index.
--- Engine status: undecided (q2).
--- Reason: `pairs` raises an error on a `Version` in q2.
--- Upstream: not filed
--- Remove when: `pairs` walks a `Version` in q2.
--- @param version pandoc.Version The version, for example `quarto.version`
--- @return integer[] parts The parts, for example `{ 1, 8, 25 }`
--- @usage local parts = engine.version_list(quarto.version)
function M.version_list(version)
  local parts = {}
  for index = 1, #version do
    parts[index] = version[index]
  end
  return parts
end

--- The cached result of `M.writes_source_code_classes`.
local source_code_classes = nil

--- Tell whether the HTML writer gives code blocks the `sourceCode` classes.
--- The pandoc of Quarto 1 writes `<code class="sourceCode python">` for a
--- Python block; `pandoc.write` in Quarto 2 writes `<pre class="python">`. The
--- writer is probed once, and the result is kept.
--- Engine status: undecided (q2).
--- Reason: `pandoc.write` in q2 gives a code block no `sourceCode` classes. A page that q2 renders has them.
--- Upstream: not filed
--- Remove when: `pandoc.write` in q2 gives the `sourceCode` classes.
--- @return boolean writes True when the HTML writer gives the `sourceCode` classes
--- @usage if not engine.writes_source_code_classes() then ... end
function M.writes_source_code_classes()
  if source_code_classes == nil then
    local html = pandoc.write(pandoc.Pandoc({ pandoc.CodeBlock('x', { class = 'python' }) }), 'html')
    source_code_classes = html:find('<code%s+class="sourceCode') ~= nil
  end
  return source_code_classes
end

return M
