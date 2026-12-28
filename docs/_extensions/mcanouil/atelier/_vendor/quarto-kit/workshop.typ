// Typst workshop parts
// The blocks of a workshop handout (objectives, prerequisites, checkpoints,
// exercises and answers), the link to an answer at the end, the terminal
// block, and the end matter parts: citation and CRediT table.
// Each block has a visible text title, so none relies on colour alone. The
// marks and the prompts only decorate, so they are artefacts.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

// Answer the head and edge colours of a block kind.
// - kind: `objectives`, `prerequisites`, `checkpoint`, `exercise` or `answer`.
#let kit-ws-style(kind) = (
  objectives: (fill: kit-surface-at("tint"), ink: kit-surface-at("accent-text"), edge: kit-surface-at("line")),
  prerequisites: (fill: kit-surface-at("tint"), ink: kit-surface-at("ink"), edge: kit-surface-at("line")),
  checkpoint: (fill: none, ink: kit-surface-at("tip-text"), edge: kit-surface-at("tip")),
  exercise: (fill: kit-surface-at("card"), ink: kit-surface-at("accent-text"), edge: kit-surface-at("accent")),
  answer: (fill: none, ink: kit-surface-at("muted"), edge: kit-surface-at("line")),
).at(kind)

// Answer the square mark before the title of a block, as an artefact.
// - ink: colour of the mark.
#let kit-ws-mark(ink) = box(baseline: 0.05em, pdf.artifact(rect(width: 0.5em, height: 0.5em, fill: ink, stroke: none)))

// Answer a workshop block: a box with a head and a body.
// - kind: `objectives`, `prerequisites`, `checkpoint`, `exercise` or `answer`.
// - title: title of the block, for example "Exercise 2.1 · Add a page".
// - body: content of the block.
// - settings: dictionary with `time` (duration text or none), `look`
//   (`band`: a filled head band, or `label`: a small label line on a filled
//   block), `dashed` (dashed edges) and `theme`, a dictionary that changes the
//   look:
//   - style: dictionary by kind of `fill`, `ink` and `edge`, over `kit-ws-style`.
//   - mark: function of the kind and the ink that answers the mark, or none.
//   - time: function of the duration text and the ink that answers the duration.
//   - radius: corner radius, 2pt by default.
//   - bar: width of the checkpoint bar, 3pt by default.
//   - gutter: gap between the parts of the head, 0.5em by default.
//   - body-size: text size of the body, or none to keep the size.
//   - dashed: dashed block edges when the settings do not set `dashed`.
#let kit-ws-block(kind, title, body, settings) = {
  let theme = settings.at("theme", default: (:))
  let style = kit-ws-style(kind) + theme.at("style", default: (:)).at(kind, default: (:))
  let mark = theme.at("mark", default: (kind, ink) => kit-ws-mark(ink))
  let pill = theme.at("time", default: (time, ink) => box(
    inset: (x: 0.45em, y: 0.2em),
    radius: 99pt,
    stroke: 0.75pt + ink,
    text(fill: ink, size: 0.85em, time),
  ))
  let body-size = theme.at("body-size", default: none)
  let time = settings.at("time", default: none)
  let look = settings.at("look", default: "band")
  let answer = kind == "answer"
  let edge = (
    paint: style.edge,
    thickness: 0.75pt,
    dash: if answer or settings.at("dashed", default: theme.at("dashed", default: false)) { "dashed" } else { none },
  )
  let stroke = if kind == "checkpoint" {
    (rest: edge + (paint: kit-surface-at("line")), left: theme.at("bar", default: 3pt) + style.edge)
  } else { edge }
  let head = grid(
    columns: (auto, 1fr, auto),
    column-gutter: theme.at("gutter", default: 0.5em),
    align: horizon,
    mark(kind, style.ink),
    text(fill: style.ink, weight: "bold", title),
    if time != none { pill(time, style.ink) },
  )
  let content = {
    set text(size: body-size) if body-size != none
    body
  }
  block(width: 100%, above: 1em, below: 1em, breakable: true, clip: true, radius: theme.at("radius", default: 2pt), stroke: stroke, {
    if look == "band" {
      block(width: 100%, below: 0pt, sticky: true, fill: style.fill, inset: (x: 1em, y: 0.6em), text(size: 0.95em, head))
      block(width: 100%, above: 0pt, inset: (x: 1em, top: 0.8em, bottom: 0.9em), content)
    } else {
      block(width: 100%, inset: 0.8em, fill: style.fill, {
        block(below: 0.6em, sticky: true, text(size: 0.8em, tracking: 0.06em, head))
        content
      })
    }
  })
}

// Answer the objectives list: each item after an empty box, as an artefact.
// - theme: dictionary with `objective-radius` (2pt by default) and
//   `objective-edge` (the edge colour of the box, `line` by default).
// - body: the list.
#let kit-ws-objectives(theme: (:), body) = {
  let mark = pdf.artifact(box(
    width: 0.75em,
    height: 0.75em,
    baseline: 0.1em,
    radius: theme.at("objective-radius", default: 2pt),
    stroke: 1pt + theme.at("objective-edge", default: kit-surface-at("line")),
  ))
  set list(marker: mark, body-indent: 0.6em)
  body
}

// Answer the link from an exercise to its answer at the end: "Answer: page n".
// - target: label of the heading of the answer.
// - label: text of the link, with `{page}` for the page number.
#let kit-ws-answer-link(target, label: "{page}") = context {
  let number = counter(page).at(target).first()
  block(above: 0.8em, link(target, label.replace("{page}", str(number))))
}

// Answer the heading of the answers at the end of a handout, on a new page.
// - title: text of the heading.
#let kit-ws-answers-heading(title) = {
  pagebreak(weak: true)
  heading(level: 1, numbering: none, title)
}

// Answer the highlighter of a terminal block: the `Skylighting` function of
// Pandoc, with the prompt before each command line and every token in the
// code ink, on the code background. The call of a terminal block shadows
// `Skylighting` with it for that block only, because Pandoc gives a
// highlighted line no other hook.
// - prompts: numbers of the lines that start with a prompt.
// - prompt: prompt text.
#let kit-terminal-skylighting(prompts: (), prompt: "$$") = (fill: none, number: false, start: 1, sourcelines) => {
  let ink = kit-surface-at("code-ink")
  let mark = pdf.artifact(text(fill: kit-surface-at("accent"), raw(prompt + " ")))
  let lines = sourcelines.enumerate().map(((index, line)) => {
    if number {
      box(width: if start + sourcelines.len() > 999 { 30pt } else { 24pt }, pdf.artifact(text(fill: ink, [#(start + index)])))
    }
    if (index + 1) in prompts { mark }
    line
    raw("\n")
  })
  block(fill: kit-surface-at("code-bg"), width: 100%, inset: 8pt, radius: 2pt, {
    set text(fill: ink)
    show raw: set text(fill: ink)
    lines.join()
  })
}

// The citation of a handout: a dictionary of `title`, `label` and `body`, or
// none. The template shows it after the bibliography.
#let kit-citation-data = state("kit-citation-data", none)

// Answer the citation section, where the template calls it after the
// bibliography: a heading, the "cite as" line in the muted colour, then the
// entry. It answers nothing when the handout has no citation.
#let kit-citation-section() = context {
  let data = kit-citation-data.final()
  if data != none {
    kit-back-matter-next.update(true)
    heading(level: 1, numbering: none, data.title)
    block(below: 0.6em, text(fill: kit-surface-at("muted"), data.label))
    data.body
  }
}

// Answer the CRediT table: the roles as rows, the authors as columns, and the
// degree of each contribution in the cells.
// - title: text of the heading.
// - head: header row, the role label then the author names.
// - rows: one array for each role, the role then the degree for each author.
// - legend: line under the table, or none.
// - framed: the table in a tinted frame with a bold title in place of a heading.
#let kit-credit-table(title, head, rows, legend: none, framed: false) = {
  let grid-table = {
    set text(size: 0.9em)
    table(
      columns: (1fr,) + (auto,) * (head.len() - 1),
      align: (col, _) => if col == 0 { left } else { center },
      inset: (x: 0.6em, y: 0.45em),
      stroke: (x: none, y: 0.5pt + kit-surface-at("line")),
      table.header(..head.map(cell => text(weight: "bold", cell))),
      ..rows.flatten(),
    )
    if legend != none {
      v(0.2em)
      text(size: 0.85em, fill: kit-surface-at("muted"), legend)
    }
  }
  if framed {
    block(breakable: false, width: 100%, above: 2em, fill: kit-surface-at("tint"), stroke: 0.5pt + kit-surface-at("line"), inset: 0.8em, {
      text(weight: "bold", title)
      v(0.4em)
      grid-table
    })
  } else {
    kit-back-matter-next.update(true)
    heading(level: 1, numbering: none, title)
    grid-table
  }
}
