return { { Table = function(tbl)
  if not quarto.doc.is_format("typst") then return nil end
  return pandoc.Blocks({ pandoc.RawBlock("typst", "#kit-fit-table["), tbl, pandoc.RawBlock("typst", "]") })
end } }
