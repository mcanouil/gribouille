// Typst contents and dividers
// The table of contents of the document, the contents page of a chapter, and
// the divider pages of a chapter and of a book part. Every contents entry
// links to its heading; the dot leaders and the rules are artefacts.
// `chapters.lua` marks the headings that these functions read: a
// nested level-1 heading has `bookmarked: true`, a part heading follows a
// kit-part-next update, and each top-level level-1 heading is followed by
// kit-chapter-end().
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

// The kind of the part of the document in force: "chapter", or "appendix"
// for the appendices of a book. The code that starts the appendices updates
// it.
#let kit-part = state("kit-part", "chapter")

// The part that typst-extras sets: "body", "appendix" or "supplementary". It
// is the state of the typst-extras library, read by its key, so that it works
// when typst-extras is not active.
#let kit-extras-part = state("typst-extras-part", "body")

// Whether the next level-1 heading is a book part.
#let kit-part-next = state("kit-part-next", false)

// Whether the next level-1 heading starts back matter that the document
// generates, such as the funding or the bibliography, which gets no divider.
#let kit-back-matter-next = state("kit-back-matter-next", false)

// The introduction line of the next chapter divider, or none.
#let kit-chapter-intro = state("kit-chapter-intro", none)

// The text style of the body (font, weight and size), which kit-chapters()
// keeps, so that the introduction line of a divider, drawn by the show rule
// of its heading, reads as body text and not in the style of the heading.
#let kit-body-text = state("kit-body-text", none)

// Settings of the chapter pages, see kit-chapters().
#let kit-chapter-defaults = (
  dividers: false,
  chapter-contents: false,
  depth: 2,
  kicker: auto,
  rule: "plain",
  link-fill: auto,
  divider: (:),
  part: (:),
)

// The chapter page settings in force, set by kit-chapters().
#let kit-chapter-settings = state("kit-chapter-settings", kit-chapter-defaults)

// Answer a rule of a style, as an artefact.
// - style: "plain", "gilded" or none.
// - length: length of the rule.
#let kit-styled-rule(style, length) = {
  if style == "gilded" { kit-gilded(length) } else if style == "plain" { kit-rule(length) }
}

// Answer the kind of the part of a location: "appendix" or "supplementary"
// from typst-extras, else the kind of kit-part.
// - loc: a location.
#let kit-part-at(loc) = {
  let extras = kit-extras-part.at(loc)
  if extras != "body" { extras } else { kit-part.at(loc) }
}

// Answer whether a heading is a chapter: a level-1 heading that is listed and
// not nested.
// - it: a heading.
#let kit-is-chapter(it) = it.level == 1 and it.outlined and it.bookmarked != true

// Answer the number of a numbered chapter, without a label: the letter of an
// appendix, such as "A", else the number of its own numbering, such as "3".
// - chapter: a numbered level-1 heading.
// - appendix-letters: whether an appendix shows its letter.
#let kit-chapter-number(chapter, appendix-letters: true) = {
  let levels = counter(heading).at(chapter.location())
  if appendix-letters and kit-part-at(chapter.location()) == "appendix" {
    numbering("A", ..levels)
  } else {
    numbering(chapter.numbering, ..levels)
  }
}

// Answer the label of a chapter and its number, for example "Chapter 3" or
// "Appendix A", or the label alone for an unnumbered chapter.
// - chapter: a level-1 heading.
#let kit-chapter-label(chapter) = {
  let part = kit-part-at(chapter.location())
  let label = kit-label(if part in ("appendix", "supplementary") { "kit-" + part } else { "kit-chapter" })
  if chapter.numbering == none { label } else { label + " " + kit-chapter-number(chapter) }
}

// Answer dot leaders that fill the rest of a line, as an artefact.
#let kit-leaders() = box(width: 1fr, pdf.artifact(text(fill: kit-paint("muted"), repeat[.#h(0.3em)])))

// Answer the table of contents of the document. An appendix entry shows its
// letter in the number column, as a chapter shows its number, in place of the
// "Appendix A" label that typst-extras writes in the heading.
// - depth: deepest heading level that it lists.
// - appendix-letters: whether an appendix entry shows its letter.
// - title: title of the contents, or auto for the Typst title of the language.
#let kit-contents(depth: 2, appendix-letters: true, title: auto) = {
  show link: set text(fill: kit-paint("ink"))
  show outline.entry.where(level: 1): set block(above: 1.1em)
  show outline.entry.where(level: 1): set text(weight: "bold")
  show outline.entry.where(level: 1): it => {
    let target = it.element
    if (
      not appendix-letters
        or target.func() != heading
        or target.numbering == none
        or kit-part-at(target.location()) != "appendix"
    ) {
      return it
    }
    link(target.location(), it.indented(kit-chapter-number(target), it.inner()))
  }
  set outline.entry(fill: kit-leaders())
  outline(title: title, depth: depth)
}

// Answer the headings that the contents of a chapter list: the listed
// headings after the chapter and before the next chapter, down to a depth. A
// nested level-1 heading does not end the chapter.
// - chapter: the level-1 heading.
// - depth: how many levels under the chapter it lists.
#let kit-chapter-entries(chapter, depth) = {
  let next = query(heading.where(level: 1).after(chapter.location(), inclusive: false)).filter(it => it.bookmarked != true)
  let scope = selector(heading).after(chapter.location(), inclusive: false)
  if next.len() > 0 {
    scope = scope.before(next.first().location(), inclusive: false)
  }
  query(scope).filter(it => it.outlined and it.level > 1 and it.level <= depth + 1)
}

// Answer the contents of the chapter in force: an optional kicker, the "In
// this chapter" heading, a rule, then one linked entry for each section, with
// dot leaders and the page number. Each entry marks its page as a contents
// surface, so every page of a long list has the same furniture.
// - depth: how many levels under the chapter it lists.
// - kicker: text above the heading, auto for the chapter label, such as
//   "Chapter 3", or none.
// - rule: "plain", "gilded" or none.
// - link-fill: colour of the entries of the first level, auto for the text
//   colour.
#let kit-chapter-contents(depth: 2, kicker: none, rule: "plain", link-fill: auto) = context {
  let chapters = query(heading.where(level: 1).before(here())).filter(kit-is-chapter)
  if chapters.len() == 0 { return }
  let chapter = chapters.last()
  let entries = kit-chapter-entries(chapter, depth)
  if entries.len() == 0 { return }
  let entry(it) = {
    let level = it.level - 1
    let number = if it.numbering != none {
      text(fill: kit-paint("accent-text"), numbering(it.numbering, ..counter(heading).at(it.location())))
      h(0.6em)
    }
    let page = text(number-width: "tabular", str(counter(page).at(it.location()).first()))
    let line = [#number#it.body#h(0.4em)#kit-leaders()#h(0.4em)#page]
    block(
      above: if level == 1 { 0.9em } else { 0.45em },
      below: 0pt,
      inset: (left: (level - 1) * 1.6em),
      link(it.location(), if level == 1 { text(weight: "bold", line) } else { text(fill: kit-paint("muted"), line) }),
    )
  }
  show link: set text(fill: if link-fill == auto { kit-paint("ink") } else { link-fill })
  kit-page-surface("contents", header: true)
  let kicker = if kicker == auto { kit-chapter-label(chapter) } else { kicker }
  if kicker != none { block(below: 0.4em, kit-kicker(kicker)) }
  heading(level: 2, numbering: none, outlined: false, bookmarked: false, kit-label("kit-in-this-chapter"))
  block(above: 0.6em, below: 1em, kit-styled-rule(rule, 30%))
  for it in entries {
    kit-page-surface("contents", header: true)
    entry(it)
  }
}

// Answer the background of a divider page.
// - ground: "flat" for the page colour, "ground" for the ground gradient.
// - motif: content drawn over the ground, or none.
#let kit-divider-background(ground, motif) = {
  assert(ground in ("flat", "ground"), message: "kit divider: ground must be \"flat\" or \"ground\", not " + repr(ground) + ".")
  if ground == "ground" {
    pdf.artifact(place(top + left, rect(
      width: 100%,
      height: 100%,
      stroke: none,
      fill: gradient.linear(kit-paint("ground-1"), kit-paint("ground-2"), angle: 45deg),
    )))
  }
  motif
}

// Answer a function that wraps a part of a divider, or the identity for none.
// - guard: a function that takes content and answers content, or none.
#let kit-divider-guard(guard) = if guard == none { it => it } else { guard }

// Settings of kit-part-divider().
#let kit-part-defaults = (
  ground: "flat",
  kicker: auto,
  motif: none,
  rule: "plain",
  clearance: 0pt,
  top: 1fr,
  bottom: 1fr,
  title-fill: auto,
  footer: none,
  guard: none,
)

// Answer the divider page of a book part: a kicker, the title and a rule, on
// a page of its own with no header and no footer.
// - title: the title of the part.
// - settings:
//   - ground: "flat" or "ground".
//   - kicker: text above the title, auto for the "Part" label, or none.
//   - motif: content drawn in the page background, or none.
//   - rule: "plain", "gilded" or none.
//   - clearance: space kept at the top of the page before `top`, for
//     example to start below a corner motif.
//   - top, bottom: space above the kicker and below the rule.
//   - title-fill: colour of the title on a flat ground, auto for the text
//     colour.
//   - footer: content of the page footer, or none.
//   - guard: a function that wraps the kicker and the title, for example to
//     keep them clear of a corner motif, or none.
#let kit-part-divider(title, settings: (:)) = {
  let settings = kit-part-defaults + settings
  let ground = settings.ground == "ground"
  let guard = kit-divider-guard(settings.guard)
  let title-fill = if ground or settings.title-fill == auto { kit-paint(if ground { "on-ground-title" } else { "ink" }) } else { settings.title-fill }
  kit-page-surface("divider", footer: settings.footer, background: kit-divider-background(settings.ground, settings.motif))
  v(settings.clearance)
  v(settings.top)
  let kicker = if settings.kicker == auto { kit-label("kit-part") } else { settings.kicker }
  if kicker != none {
    block(below: 0.8em, guard(kit-kicker(kicker, fill: if ground { kit-paint("on-ground-accent") } else { auto })))
  }
  block(guard(text(size: 2.4em, weight: "bold", fill: title-fill, title)))
  block(above: 1em, kit-styled-rule(settings.rule, 35%))
  v(settings.bottom)
  pagebreak()
}

// Settings of kit-chapter-divider().
#let kit-divider-defaults = (
  ground: "flat",
  number-size: 1em,
  page: true,
  motif: none,
  rule: "plain",
  clearance: 0pt,
  top: 1fr,
  bottom: 1fr,
  title-fill: auto,
  footer: none,
  guard: none,
  unnumbered: false,
)

// Answer the divider of a chapter: its number, its title, a rule and the
// introduction line. With `page`, the divider is a page of its own with no
// header and no footer, and it ends that page.
// - number: the number line, such as "3" or "Chapter 3", or none.
// - title: the title of the chapter.
// - intro: the introduction line, or none.
// - settings:
//   - ground: "flat" or "ground".
//   - number-size: size of the number; 1em writes the number line as a
//     kicker, a larger size as a large number with a gradient fill.
//   - page: whether the divider is a page of its own.
//   - motif: content drawn in the page background, or none.
//   - rule: "plain", "gilded" or none.
//   - clearance: space kept at the top of a page of its own before `top`,
//     for example to start below a corner motif.
//   - top, bottom: space above the number and below the introduction line,
//     on a page of its own.
//   - title-fill: colour of the title on a flat ground, auto for the text
//     colour.
//   - footer: content of the page footer, or none.
//   - guard: a function that wraps the number line and the title, for
//     example to keep them clear of a corner motif, or none.
//   - unnumbered: an unnumbered chapter also starts a divider, with the
//     chapter label alone, and a chapter contents page (kit-chapter()).
#let kit-chapter-divider(number, title, intro: none, settings: (:)) = {
  let settings = kit-divider-defaults + settings
  let ground = settings.ground == "ground"
  let on(name, flat) = kit-paint(if ground { name } else { flat })
  let guard = kit-divider-guard(settings.guard)
  let title-fill = if ground or settings.title-fill == auto { on("on-ground-title", "ink") } else { settings.title-fill }
  if settings.page {
    kit-page-surface("divider", footer: settings.footer, background: kit-divider-background(settings.ground, settings.motif))
    v(settings.clearance)
    v(settings.top)
  }
  if number != none {
    if settings.number-size <= 1em {
      block(below: 0.8em, guard(kit-kicker(number, fill: on("on-ground-accent", "accent-text"))))
    } else {
      block(below: 0.2em, box(text(
        size: settings.number-size,
        weight: "bold",
        fill: gradient.linear(kit-paint("accent-high"), on("on-ground-accent", "accent"), angle: 90deg),
        number,
      )))
    }
  }
  block(guard(text(size: 2.4em, weight: "bold", fill: title-fill, title)))
  block(above: 1em, below: 1em, kit-styled-rule(settings.rule, 35%))
  if intro != none {
    let fill = on("on-ground-text", "muted")
    block(width: 85%, context {
      let body = kit-body-text.get()
      if body == none {
        text(size: 1.1em, fill: fill, intro)
      } else {
        text(font: body.font, weight: body.weight, size: 1.1 * body.size, fill: fill, intro)
      }
    })
  }
  if settings.page {
    v(settings.bottom)
    pagebreak()
  }
}

// Show rule of level-1 headings for the chapter pages. A heading that is not
// listed, or a nested heading, stays as it is. With `dividers`, a part starts
// a part divider, a numbered chapter starts a chapter divider, and an
// unnumbered chapter starts a new page, or a divider with the `unnumbered`
// divider setting. Back matter after a kit-back-matter-next update starts a
// new page with no divider. With `chapter-contents` only, a
// chapter starts a new page.
// Set the settings with kit-chapter-settings.update() first.
// - it: the heading.
#let kit-chapter(it) = context {
  let settings = kit-chapter-settings.get()
  if not kit-is-chapter(it) or not (settings.dividers or settings.chapter-contents) { return it }
  let divider = kit-divider-defaults + (rule: settings.rule) + settings.divider
  let back-matter = kit-back-matter-next.get()
  pagebreak(weak: true)
  if back-matter { kit-back-matter-next.update(false) }
  if not settings.dividers or back-matter {
    it
  } else if kit-part-next.get() {
    kit-part-divider(it.body, settings: (rule: settings.rule) + settings.part)
  } else if it.numbering == none and not divider.unnumbered {
    it
  } else {
    let number = if divider.number-size <= 1em { kit-chapter-label(it) } else if it.numbering != none { kit-chapter-number(it) }
    kit-chapter-divider(number, it.body, intro: kit-chapter-intro.get(), settings: divider)
  }
}

// End the chapter page that a level-1 heading starts: the contents page of a
// chapter with `chapter-contents`, then a page break before the body.
// `chapters.lua` writes the call after each top-level level-1
// heading.
#let kit-chapter-end() = context {
  let settings = kit-chapter-settings.get()
  let chapters = query(heading.where(level: 1).before(here()))
  let chapter = if chapters.len() > 0 { chapters.last() }
  if chapter != none and kit-is-chapter(chapter) and not kit-part-next.get() {
    let unnumbered = settings.divider.at("unnumbered", default: false)
    let paged = not settings.dividers or chapter.numbering != none or unnumbered
    if settings.chapter-contents and paged and kit-chapter-entries(chapter, settings.depth).len() > 0 {
      kit-chapter-contents(depth: settings.depth, kicker: settings.kicker, rule: settings.rule, link-fill: settings.link-fill)
      pagebreak()
    }
  }
  kit-part-next.update(false)
  kit-chapter-intro.update(none)
}

// Turn the chapter pages on for a document: a show rule for kit-chapter().
// - settings: `dividers` and `chapter-contents` (switches), `depth` of the
//   chapter contents, `kicker` of the chapter contents, `rule` ("plain",
//   "gilded" or none), `link-fill` of the chapter contents, `divider`
//   (settings of kit-chapter-divider()) and `part` (settings of
//   kit-part-divider()).
// - body: the content of the document.
#let kit-chapters(settings: (:), body) = {
  kit-chapter-settings.update(kit-chapter-defaults + settings)
  context kit-body-text.update((font: text.font, weight: text.weight, size: text.size))
  show heading.where(level: 1): kit-chapter
  body
}
