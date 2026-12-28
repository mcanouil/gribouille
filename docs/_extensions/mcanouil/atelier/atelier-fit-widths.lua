-- Drop the widths that Pandoc derives from the source of a table.
return { { Table = function(tbl)
  if not quarto.doc.is_format("typst") then return nil end
  for i, spec in ipairs(tbl.colspecs) do tbl.colspecs[i] = { spec[1], nil } end
  return tbl
end } }
