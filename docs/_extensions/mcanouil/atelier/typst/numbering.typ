// Atelier gives this partial in place of the `numbering.typ` of Quarto. A
// book numbers its figures, tables, equations, callouts and theorems within
// their chapter, as in HTML. A single document keeps the numbers of Quarto.
// Remove when: never.
$if(crossref.chapters)$
// The chapter that holds `place`, or none.
#let atelier-chapter-at(place) = query(selector(heading.where(level: 1)).before(place)).at(-1, default: none)
// The number `values` in `pattern`, after the number of the chapter that holds
// `place`: "1" in a chapter, "A" in an appendix, none in an unnumbered chapter.
#let atelier-in-chapter-at(place, pattern, ..values) = {
  let chapter = atelier-chapter-at(place)
  if chapter == none or chapter.numbering == none {
    numbering(pattern, ..values)
  } else {
    let number = numbering(chapter.numbering, counter(heading).at(chapter.location()).first())
    [#number.trim(".", at: end).#numbering(pattern, ..values)]
  }
}
// Typst calls a numbering function at the place of the numbered element, so a
// reference keeps the number of its target.
#let atelier-in-chapter(pattern, ..values) = atelier-in-chapter-at(here(), pattern, ..values)
#let equation-numbering = (..values) => [(#atelier-in-chapter("1", ..values))]
#let callout-numbering = atelier-in-chapter.with("1")
#let subfloat-numbering(n-super, subfloat-idx) = atelier-in-chapter("1a", n-super, subfloat-idx)
#let theorem-inherited-levels = 1
#let theorem-numbering(loc) = {
  let chapter = atelier-chapter-at(loc)
  if chapter != none and type(chapter.numbering) == str and chapter.numbering.starts-with("A") { "A.1" } else { "1.1" }
}
$else$
#let equation-numbering = "(1)"
#let callout-numbering = "1"
#let subfloat-numbering(n-super, subfloat-idx) = {
  numbering("1a", n-super, subfloat-idx)
}
#let theorem-inherited-levels = 0
#let theorem-numbering(loc) = "1.1"
$endif$

// The theorem render function of Quarto, unchanged.
#let theorem-render(prefix: none, title: "", full-title: auto, body) = {
  if full-title != "" and full-title != auto and full-title != none {
    strong[#full-title.]
    h(0.5em)
  }
  body
}
