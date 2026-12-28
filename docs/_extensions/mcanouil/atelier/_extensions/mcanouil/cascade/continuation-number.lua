--- Reveal.js Cascade - Continuation number
--- @module "continuation-number"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @description Show the section number on a heading that a `---` slide
---   repeats.
---   The `cascade` filter marks each repeated heading `unnumbered unlisted`,
---   so Quarto counts the section once and lists it once.
---   Quarto numbers the sections after that filter has run, so this filter
---   runs later.
---   It copies the number of the last numbered heading of the same level
---   onto each marked heading, and removes the mark.
---   A document that does not number its sections has no number to copy, and
---   the headings are left as they are.

local MARKER = 'cascade-continuation'
local NUMBER_CLASS = 'header-section-number'

--- Find the number span that Quarto put at the start of a heading.
--- @param header pandoc.Header The heading.
--- @return pandoc.Span|nil The span, or `nil` when the heading has no number.
local function number_span(header)
  local first = header.content[1]
  if first and first.t == 'Span' and first.classes:includes(NUMBER_CLASS) then
    return first
  end
  return nil
end

--- Copy the number of the section that each repeated heading continues.
--- Parameter and return types are provided by the Quarto Lua plugin.
local function process_document(doc)
  local last_number = {}
  return doc:walk({
    Header = function(header)
      if header.classes:includes(MARKER) then
        header.classes = header.classes:filter(function(class)
          return class ~= MARKER
        end)
        local span = last_number[header.level]
        if span then
          header.content:insert(1, pandoc.Space())
          header.content:insert(1, span:clone())
        end
        return header
      end
      local span = number_span(header)
      if span then
        last_number[header.level] = span
      end
      return nil
    end,
  })
end

return {
  { Pandoc = process_document },
}
