--- @module "data-uri"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Image files: their kind, their bytes and their data URI
--- @description Reads an image file of the document, checks its kind, and
--- answers it as a data URI, so that an HTML page or a deck carries the image
--- and no path can break.

local M = {}

--- @type table<string, { mime: string, typst: string }> MIME type and Typst image format of each file extension.
M.KINDS = {
  svg = { mime = 'image/svg+xml', typst = 'svg' },
  png = { mime = 'image/png', typst = 'png' },
  jpg = { mime = 'image/jpeg', typst = 'jpg' },
  jpeg = { mime = 'image/jpeg', typst = 'jpg' },
  gif = { mime = 'image/gif', typst = 'gif' },
  webp = { mime = 'image/webp', typst = 'webp' },
}

--- Answer the kind of an image file from its extension.
--- @param path string Image file
--- @param what string What the image is, for the message, for example `logo`
--- @return { mime: string, typst: string } Kind
function M.kind(path, what)
  local kind = M.KINDS[(path:match('%.([^./\\]+)$') or ''):lower()]
  if kind == nil then
    assert(false, string.format('the %s "%s" must be an svg, png, jpg, gif or webp file.', what, path))
  end
  return kind
end

--- Read a file.
--- @param path string File
--- @param what string What the file is, for the message
--- @return string Content
function M.read(path, what)
  local file = io.open(path, 'rb')
  if not file then
    assert(false, string.format('cannot open the %s %s.', what, path))
  end
  local content = file:read('a')
  file:close()
  return content
end

--- Answer the place of a file that the front matter names: an absolute path
--- stays, any other path is relative to the input file.
--- @param path string Path as the front matter gives it
--- @return string Path to open
function M.from_document(path)
  if path:sub(1, 1) == '/' or quarto.doc.input_file == nil then
    return path
  end
  return pandoc.path.join({ pandoc.path.directory(quarto.doc.input_file), path })
end

--- Answer an image file as a data URI.
--- @param path string Image file
--- @param what string What the image is, for the messages
--- @return string Data URI
function M.encode(path, what)
  local mime = M.kind(path, what).mime
  return 'data:' .. mime .. ';base64,' .. quarto.base64.encode(M.read(path, what))
end

--- Answer SVG markup as a CSS `url()` value, for a mask or an image.
--- @param markup string SVG markup
--- @return string CSS value, such as `url("data:image/svg+xml,...")`
function M.svg_url(markup)
  local encoded = markup:gsub('[^%w%-%._~/:=,]', function(char)
    return string.format('%%%02X', char:byte())
  end)
  return 'url("data:image/svg+xml,' .. encoded .. '")'
end

return M
