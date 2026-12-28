// Typst page chrome
// The page set-up: paper, margins, page colour, the header and footer slots,
// the page number, the running chapter title, the gilded left edge, and the
// page surfaces: pages that a mark gives their own header, footer and
// background, such as a cover or a chapter divider.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

// Colours of the tokens that a document can lack, for example when its
// palette leaves a derived token out.
#let kit-paint-fallback = (
  paper: white,
  ink: black,
  muted: luma(35%),
  tint: luma(95%),
  card: white,
  line: luma(80%),
)

// Answer the colour of a token of `kit-tokens`, or a neutral colour when the
// document has no such token.
// - name: token name, for example "accent-text".
#let kit-paint(name) = {
  if name in kit-tokens { kit-surface-at(name) } else { kit-paint-fallback.at(name, default: black) }
}

// Mark the page that holds the mark as a surface. kit-page() gives that page
// the header, footer and background of the mark.
// - kind: name of the surface, for example "cover", "divider", "contents" or
//   "closing".
// - header: whether the page shows the header.
// - footer: content of the footer, auto for the footer of body pages, or none.
// - background: content of the background, auto for the background of body
//   pages, or none.
#let kit-page-surface(kind, header: false, footer: auto, background: auto) = [#metadata((
    kind: kind,
    header: header,
    footer: footer,
    background: background,
  ))<kit-page-surface>]

// Answer the surface of a page, from its first mark, or none.
// - number: page number.
#let kit-page-surface-at(number) = {
  let marks = query(<kit-page-surface>).filter(it => it.location().page() == number)
  if marks.len() > 0 { marks.first().value }
}

// Lay out a header or footer as three cells, aligned left, centred and
// aligned right. An empty cell renders nothing.
#let kit-slots(left: none, centre: none, right: none) = grid(
  columns: (1fr, auto, 1fr),
  column-gutter: 1em,
  align: (std.left + horizon, std.center + horizon, std.right + horizon),
  left, centre, right,
)

// Answer the page number as "n / total", with tabular figures.
// - format: numbering pattern of both numbers, for example "1" or "i".
#let kit-page-number(format: "1") = context text(number-width: "tabular")[
  #numbering(format, counter(page).get().first()) / #numbering(format, counter(page).final().first())
]

// Distance below the top margin within which a chapter heading counts as the
// start of its page.
#let kit-chapter-top-tolerance = 2pt

// Answer the top margin of the current page, from the page settings.
// Typst gives `auto` the margin of 2.5/21 of the smaller side of the page.
#let kit-page-top-margin() = {
  let margin = page.margin
  if type(margin) == dictionary {
    margin = margin.at("top", default: margin.at("y", default: margin.at("rest", default: auto)))
  }
  let side = calc.min(page.width, page.height)
  if margin == auto { return side * 2.5 / 21 }
  if type(margin) == relative { return margin.length.to-absolute() + margin.ratio * page.height }
  if type(margin) == ratio { return margin * page.height }
  margin.to-absolute()
}

// Answer the title of the chapter in force at the top of the page: the last
// listed level-1 heading on an earlier page, or at the very top of this page,
// with its number when it has one. A chapter that starts lower on the page
// shows from the next page on. A nested heading (`bookmarked: true`) and a
// heading that is not outlined, such as the closing heading, are not
// chapters.
#let kit-chapter-title() = context {
  let number = here().page()
  let top = kit-page-top-margin() + kit-chapter-top-tolerance
  let in-force = query(heading.where(level: 1)).filter(it => {
    if not it.outlined or it.bookmarked == true { return false }
    let position = it.location().position()
    position.page < number or (position.page == number and position.y <= top)
  })
  if in-force.len() > 0 {
    let chapter = in-force.last()
    if chapter.numbering != none {
      numbering(chapter.numbering, ..counter(heading).at(chapter.location()))
      h(0.5em)
    }
    chapter.body
  }
}

// Answer a gilded rule: accent-low, accent-high, accent-low from left to
// right, as an artefact.
// - length: length of the rule.
// - thickness: thickness of the rule.
#let kit-gilded(length, thickness: 2.5pt) = pdf.artifact(box(
  width: length,
  height: thickness,
  radius: thickness / 2,
  fill: gradient.linear(kit-paint("accent-low"), kit-paint("accent-high"), kit-paint("accent-low")),
))

// Answer a plain rule in the accent colour, as an artefact.
// - length: length of the rule.
// - thickness: thickness of the rule.
#let kit-rule(length, thickness: 2pt) = pdf.artifact(line(length: length, stroke: thickness + kit-paint("accent")))

// Answer the gilded left page edge, from top to bottom accent-high, accent,
// accent-low, placed in the page background as an artefact.
// - thickness: width of the edge.
#let kit-gilded-edge(thickness: 2mm) = pdf.artifact(place(top + left, rect(
  width: thickness,
  height: 100%,
  stroke: none,
  fill: gradient.linear(
    (kit-paint("accent-high"), 0%),
    (kit-paint("accent"), 45%),
    (kit-paint("accent-low"), 100%),
    angle: 90deg,
  ),
)))

// Answer the header or the footer content, padded from where it starts to
// the header and footer frame. The pad is negative over a note column.
// - frame: auto to keep the width of the text area, or (left: length,
//   right: length), the distances of the content from the page edges.
// - body: the content of the header or of the footer.
#let kit-page-frame(frame, body) = {
  if frame == auto { return body }
  context {
    let x = here().position().x
    layout(size => pad(left: frame.left - x, right: frame.right - (page.width - x - size.width), body))
  }
}

// Set up the pages of a document.
// - paper: paper size.
// - margin: page margins, or auto to keep the margins that the page has.
// - frame: header and footer frame, see kit-page-frame().
// - header: content of the header of body pages, from kit-slots(), or none.
// - footer: content of the footer of body pages, or none.
// - edge: "gilded" for the gilded left edge of body pages, or none.
// - background: content of the background of body pages, or none.
// - body: the content of the document.
//
// A page with a kit-page-surface() mark takes the header, footer and
// background of the mark. The header and the footer only decorate, so they
// are artefacts. PDF/UA-1 forbids a link in an artefact, so a link in their
// text shows as its text. In Typst 0.15 a citation, a cross-reference and a
// footnote are links that no `show link` rule reaches, so they are hidden. A
// hidden footnote still steps the footnote counter, so it steps it back.
#let kit-page(paper: "a4", margin: auto, frame: auto, header: none, footer: none, edge: none, background: none, body) = {
  assert(edge in (none, "gilded"), message: "kit-page: edge must be \"gilded\" or none, not " + repr(edge) + ".")
  let furniture(content) = pdf.artifact({
    show link: it => it.body
    show cite: none
    show ref: none
    show footnote: it => counter(footnote).update(n => n - 1)
    text(size: 8pt, fill: kit-paint("muted"), content)
  })
  let surface() = {
    let own = kit-page-surface-at(here().page())
    if own == none { (header: true, footer: auto, background: auto) } else { own }
  }
  let body-background = {
    if edge == "gilded" { kit-gilded-edge() }
    background
  }
  set page(margin: margin) if margin != auto
  set page(
    paper: paper,
    fill: kit-paint("paper"),
    header: context if surface().header and header != none {
      furniture(kit-page-frame(frame, block(width: 100%, inset: (bottom: 3pt), stroke: (bottom: 0.5pt + kit-paint("line")), header)))
    },
    footer: context {
      let own = surface().footer
      let content = if own == auto { footer } else { own }
      if content != none { furniture(kit-page-frame(frame, content)) }
    },
    background: context {
      let own = surface().background
      if own == auto { body-background } else { own }
    },
  )
  body
}
