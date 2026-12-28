// Atelier - Typst local layout
// Margin content with no note column on the page. A margin note sits beside
// the paragraph that follows it, in a grid cell of `atelier-note-width`, or in
// an aside in place when no paragraph follows or the text is too narrow. The
// template includes this partial only when the document has no
// `margin-geometry`: then Quarto defines none of its margin helpers, and the
// helpers here take the names that Quarto's filters call (`note`,
// `notefigure`, `column-sidenote`, `wideblock` and the `column-*` helpers).
// Remove when: never. The local layout is Atelier design.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

#let atelier-note-width = $if(atelier-note.width)$$atelier-note.width$$else$40mm$endif$
#let atelier-note-gap = $if(atelier-note.gap)$$atelier-note.gap$$else$8mm$endif$
#let atelier-note-depth = state("atelier-note-depth", 0)
#let atelier-notes = state("atelier-notes", ())

// Answer content with every note in it shown in place, so that a note in a
// note, an aside or a page-foot footnote does not wait for a note cell. The
// calls nest.
#let atelier-in-place(body) = {
  atelier-note-depth.update(depth => depth + 1)
  body
  atelier-note-depth.update(depth => depth - 1)
}

#let atelier-note-text(body) = {
  set text(size: 0.85em, fill: atelier-colour("muted"))
  set par(justify: false)
  show figure: set block(width: 100%)
  body
}

// Answer notes as a block as wide as its container, with a rule on the left.
#let atelier-aside(body) = block(
  width: 100%,
  inset: (left: 0.8em, y: 0.2em),
  stroke: (left: 1.5pt + atelier-colour("control-border")),
  atelier-note-text(body),
)

// Answer a margin note: in place in an open note cell, or under the
// `keep-order` argument that Quarto passes only for a margin table caption;
// nothing in the contents and the page header; else the note waits for the
// next `atelier-beside` or `atelier-notes-flush`. The `alignment`, `dy` and
// `shift` arguments have no effect with no note column.
#let note(..args, body) = context {
  if atelier-note-mute.get() { return }
  if atelier-note-depth.get() > 0 or args.named().at("keep-order", default: false) {
    body
  } else {
    atelier-notes.update(notes => notes + (body,))
  }
}

// Answer a footnote under `reference-location: margin`: its number, and its
// body as a note, or the number and the body in parentheses in place.
#let column-sidenote(body) = context {
  let number = counter(footnote).display("1")
  if atelier-note-depth.get() > 0 {
    [ (#super(number) #body)]
  } else {
    super(number)
    atelier-notes.update(notes => notes + ([#super(number) #body],))
  }
}

// Answer a margin figure as a figure in place, with the kind, the supplement
// and the caption that Quarto passes, so that a reference to it resolves.
#let notefigure(..args, body) = {
  let named = args.named()
  figure(
    body,
    caption: named.at("caption", default: none),
    kind: named.at("kind", default: auto),
    supplement: named.at("supplement", default: auto),
  )
}

// Answer the figures in a body with the body on the left and the caption on
// the right, top aligned, in the note width. A figure with no room for both
// keeps its caption under or over it.
#let atelier-caption-beside(body) = {
  show figure: it => layout(size => {
    if it.caption == none or size.width < 3 * atelier-note-width { return it }
    grid(
      columns: (1fr, atelier-note-width),
      column-gutter: atelier-note-gap,
      it.body,
      align(left + top, atelier-note-text(it.caption)),
    )
  })
  body
}

// Answer a side margin of the page, in points: `key` is `left` or `right`.
// `auto` and relative values resolve as in `kit-page-top-margin`.
#let atelier-side-margin(key) = {
  let margin = page.margin
  let value = if type(margin) == dictionary {
    margin.at(key, default: margin.at("x", default: margin.at("rest", default: auto)))
  } else {
    margin
  }
  if value == auto { return calc.min(page.width, page.height) * 2.5 / 21 }
  if type(value) == ratio { return value * page.width }
  if type(value) == relative { return value.length.to-absolute() + value.ratio * page.width }
  value.to-absolute()
}

// Answer a block grown into the side margins by a share of each margin. The
// block grows only when its container is the full text width, so it keeps the
// width of a page column, a callout or a grid. `side` is `both`, `left`,
// `right`, `inner` or `outer`; the page has one parity, so `inner` is the left.
#let atelier-wide(side, share, body) = layout(size => {
  let left = atelier-side-margin("left")
  let right = atelier-side-margin("right")
  if calc.abs(page.width - left - right - size.width) > 0.5pt { return body }
  let grow-left = if side in ("both", "left", "inner") { share * left } else { 0pt }
  let grow-right = if side in ("both", "right", "outer") { share * right } else { 0pt }
  pad(left: -grow-left, right: -grow-right, body)
})

// Answer a wide block. Quarto calls `wideblock` for `column-page` and
// `column-screen` alike, so both grow by half of the margin: text nearer to
// the edge leaves the safe print area, which is 10 mm from the edge on A4.
#let wideblock(side: "both", body) = atelier-wide(side, 50%, body)
#let column-body-outset(side: "both", body) = atelier-wide(side, 25%, body)
#let column-page-inset(side: "both", body) = atelier-wide(side, 37.5%, body)
#let column-screen-inset(side: "both", body) = atelier-wide(side, 50%, body)
#let column-screen-inset-shaded(body) = atelier-wide("both", 50%, block(
  width: 100%,
  fill: atelier-colour("accent-soft"),
  inset: 1em,
  body,
))

// Answer block margin content that has no paragraph to sit beside, as an
// aside in place.
#let atelier-margin-block(body) = atelier-in-place(atelier-aside(body))

// Answer the notes that wait, shown in place, after `before`, or nothing.
#let atelier-pending(before: none) = context {
  let pending = atelier-notes.get()
  if pending.len() > 0 {
    before
    atelier-in-place(pending.join(parbreak()))
  }
}

// Answer a block with its notes beside it: `note`, the block margin content
// before it, then the notes that its body stores. When the text cell would be
// narrower than one and a half note widths, the notes stack around the block.
// The note cell reads the stored notes after the block in document order,
// with no query, so the layout converges for a citation in a margin footnote.
#let atelier-beside(note: none, body) = {
  layout(size => {
    if size.width - atelier-note-width - atelier-note-gap < 1.5 * atelier-note-width {
      if note != none { atelier-margin-block(note) }
      body
      context if atelier-notes.get().len() > 0 { atelier-aside(atelier-pending()) }
    } else {
      grid(
        columns: (1fr, atelier-note-width),
        column-gutter: atelier-note-gap,
        body,
        atelier-note-text({
          if note != none { atelier-in-place(note) }
          atelier-pending(before: if note != none { parbreak() })
        }),
      )
    }
  })
  atelier-notes.update(())
}

// Answer the notes that no block took, as an aside, so that no note is lost.
#let atelier-notes-flush() = context {
  let pending = atelier-notes.get()
  if pending.len() > 0 { atelier-margin-block(pending.join(parbreak())) }
  atelier-notes.update(())
}
