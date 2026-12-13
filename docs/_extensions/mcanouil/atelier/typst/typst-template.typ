// Atelier - Typst template
// The labels, the common partials, the partials of the Atelier document, and
// `atelier-document`, the one document type for both modes, which composes
// the common page chrome, title block or cover, contents, chapter pages and
// closing page with the Atelier settings.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

#let kit-labels = $if(kit-labels)$$kit-labels$$else$(:)$endif$

// Answer the label of a key, or the key when the document has no label.
// - key: label key, for example "kit-chapter".
#let kit-label(key) = kit-labels.at(key, default: key)

$tokens.typ()$

$elements.typ()$

$motifs.typ()$

$chrome.typ()$

$authors.typ()$

$title.typ()$

$toc.typ()$

$closing.typ()$

$workshop.typ()$

$data.typ()$

$styles.typ()$

$workshop-theme.typ()$

#let atelier-body-font = state("atelier-body-font", ())

// Answer the corner motif of the preset, placed in the top right corner of
// the page, as wide as a ratio of the page.
// - ratio: width of the motif, as a fraction of the page width.
#let atelier-motif(ratio) = context {
  let motif = atelier-motif-data
  kit-motif(motif.name, motif.shapes, motif.paint, ratio * page.width, strength: motif.strength)
}

// Answer a part of the title block or of a divider page with room kept on the
// right, so that no line reaches under the corner motif of the page. The
// motif is larger on a divider page. The room follows the shapes of the motif
// that the part covers, and the lines of a narrower part can wrap to more
// lines, so the height is measured again with the room.
// - part: the content, placed in a block at the position of the part.
#let atelier-motif-guard(part) = context {
  let motif = atelier-motif-data
  let number = here().page()
  let surface = kit-page-surface-at(number)
  let ratio = if surface != none and surface.kind == "divider" { motif.ratio.large } else if number == 1 { motif.ratio.title }
  if ratio == none { return part }
  let size = ratio * page.width
  let top = here().position().y
  layout(room => {
    let inset = 0pt
    for _ in range(3) {
      let height = measure(width: room.width - inset, part).height
      let next = kit-motif-inset(motif.shapes, size, top, top + height)
      if next == inset { break }
      inset = next
    }
    pad(right: inset, part)
  })
}

// Answer the document: the text, heading, code and link styles, the page
// set-up, then the title block or the cover, the table of contents, the
// body and the closing page, after the five report switches. Code has no
// ligatures and no contextual alternates, so it reads as typed.
// - meta: dictionary of the document: title, subtitle, date, duration,
//   date-modified, doi, abstract, licence, copyright, keywords, lang, region,
//   paper, fontsize, linestretch, toc, toc-title, toc-depth, numbering, fonts
//   (base, headings, monospace, each an array or none), labels (authors,
//   published, modified, doi, keywords, abstract), logo, header and footer
//   (each a dictionary of left, centre and right content), header-shown
//   (whether a slot of the header has content), and page-line (whether the
//   page number goes on its own line below the footer).
// - body: the content of the document.
#let atelier-document(meta, body) = {
  let fonts = meta.fonts
  let switches = atelier-switches
  set document(
    title: meta.title,
    author: atelier-authors.map(author => author.name),
    keywords: meta.keywords,
  )
  set text(lang: meta.lang, region: meta.region, fill: atelier-colour("fg"))
  set text(size: meta.fontsize) if meta.fontsize != none
  set par(leading: 0.65em * meta.linestretch) if meta.linestretch != none
  set text(font: fonts.base) if fonts.base != none
  show heading: set text(fill: atelier-colour("heading"))
  show heading: set text(font: fonts.headings) if fonts.headings != none
  // A heading below level 6 shows as bold body text, as in HTML, where it is
  // a `p.heading`. It keeps its label and its counter, so a reference to it
  // works, but it shows no number and has no outline entry. Quarto's brand
  // rule sets the heading font on every level, so the rule sets the body font
  // and colour again, from the font of the body that `atelier-body-font` keeps.
  // A selector cannot compare a level, so it lists the levels 7 to 20.
  // Remove when: never.
  context atelier-body-font.update(text.font)
  let deep-heading = selector.or(..range(7, 21).map(level => heading.where(level: level)))
  show deep-heading: set heading(outlined: false)
  show deep-heading: it => context block(
    above: par.spacing,
    below: par.spacing,
    sticky: true,
    text(font: atelier-body-font.get(), fill: atelier-colour("fg"), weight: "bold", it.body),
  )
  show raw: set text(ligatures: false, features: ("calt": 0))
  show raw: set text(font: fonts.monospace) if fonts.monospace != none
  show link: set text(fill: atelier-colour("link"))
  set heading(numbering: meta.numbering)
  atelier-document-fonts.update(fonts)
  kit-kicker-tracking.update(0.08em)
  show: atelier-elements
  show heading.where(level: 1): atelier-terminal-chapter
  let rights = (meta.copyright, meta.licence).filter(it => it != none)
  let rights-line = if rights.len() > 0 { rights.join[ · ] }
  let rights-footer = if rights-line != none { align(center, rights-line) }
  let slots = kit-slots(..meta.footer)
  let footer = if meta.page-line {
    stack(spacing: 7pt, slots, align(center, kit-page-number()))
  } else {
    slots
  }
  show: kit-page.with(
    paper: meta.paper,
    header: if meta.header-shown { kit-slots(..meta.header) },
    footer: footer,
  )
  let divider = (
    top: 28%,
    title-fill: atelier-colour("heading"),
    footer: rights-footer,
    guard: atelier-motif-guard,
    motif: atelier-motif(atelier-motif-data.ratio.large),
  )
  show: kit-chapters.with(settings: (
    dividers: switches.dividers,
    chapter-contents: switches.chapter-contents,
    depth: atelier-chapter-depth,
    kicker: none,
    link-fill: atelier-colour("link"),
    divider: divider + (unnumbered: true),
    part: divider,
  ))
  let title-size = 2em
  let title-meta = (
    title: meta.title,
    subtitle: meta.subtitle,
    date: meta.date,
    date-modified: meta.date-modified,
    duration: meta.duration,
    doi: meta.doi,
    abstract: meta.abstract,
    keywords: meta.keywords,
    authors: atelier-authors,
    logo: if meta.logo != none { (meta.logo)(height: 2.2em) },
    font: fonts.headings,
  )
  let title-settings = (
    legends: false,
    marks: "text",
    places: false,
    title-size: title-size,
    title-fill: atelier-colour("heading"),
    terminal: atelier-terminal-decoration,
    terminal-fill: atelier-colour("accent-ink"),
    motif-room: atelier-motif-guard,
    labels: (
      authors: meta.labels.authors,
      date: meta.labels.published,
      modified: meta.labels.modified,
      doi: meta.labels.doi,
      duration: kit-label("kit-ws-duration"),
    ),
    radius: atelier-radius,
    frame: atelier-frame-width,
    rule-above: title-size * 0.45,
  )
  if switches.cover {
    let cover-size = 2.8em
    kit-cover(
      title-meta + (rights: rights-line),
      settings: (motif: atelier-motif(atelier-motif-data.ratio.title), terminal: atelier-terminal-decoration),
      title-settings: title-settings + (title-size: cover-size, rule-above: cover-size * 0.45),
    )
    kit-abstract(title-meta, settings: title-settings)
  } else {
    kit-page-surface("title", background: atelier-motif(atelier-motif-data.ratio.title))
    kit-title-block(title-meta, settings: title-settings)
  }
  if meta.toc {
    if switches.contents { pagebreak(weak: true) }
    kit-contents(depth: meta.toc-depth, title: meta.toc-title)
    if switches.contents { pagebreak() }
  }
  body
  kit-citation-section()
  context if kit-citation-data.final() != none { kit-chapter-end() }
  if switches.closing {
    pagebreak(weak: true)
    kit-page-surface("closing", footer: rights-footer)
    let families = (fonts.base, fonts.headings, fonts.monospace)
      .filter(it => it != none)
      .map(it => it.first())
    let labels = (:)
    for key in ("contact", "licence", "colophon", "typeset", "fonts") {
      labels.insert(key, kit-label("kit-closing-" + key))
    }
    context kit-closing-page(kit-closing-data.final(), settings: (
      level: 2,
      fonts: families,
      labels: labels,
      authors: atelier-authors,
      document-rights: if rights.len() > 0 { rights.join(linebreak()) },
    ))
  }
}
