// Atelier - Typst elements
// Quarto's elements in the Atelier look, every colour from the tokens:
// highlighting, inline code, code windows, callouts, quotes, tables,
// footnotes, term lists, highlights, theorems and proofs. Quarto's own
// definitions come before the template, so a function here with the same
// name, such as `callout` or a highlighting token, takes the place of Quarto's.
// Icons, glyphs and rules that only decorate are artefacts.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

#let atelier-radius = if atelier-preset == "terminal" { 0pt } else { 4pt }

#let atelier-frame-width = 1.125pt

// The surface that the code sits on: `page` for a code block or inline code,
// `terminal` inside a terminal block, which has its own colours.
#let atelier-code-scope = state("atelier-code-scope", "page")

// The ink of the line that a terminal block is drawing, or none. A token takes
// this ink in place of its class colour.
#let atelier-line-ink = state("atelier-line-ink", none)

// The prompt and continuation line numbers of the terminal block that is being
// drawn, or none outside a terminal block.
#let atelier-terminal-lines = state("atelier-terminal-lines", none)

// Answer the text of a token with a break point after each punctuation mark
// and every twelve characters. Typst breaks a line only at a space, so a long
// token would run out of its window. The break point is a hidden zero-width
// space: it adds no glyph, so copied text and the PDF tags stay unchanged.
// - s: text of the token.
#let atelier-break-piece = regex("[^_\\-/.,:;=?&#%]{1,12}[_\\-/.,:;=?&#%]?|[_\\-/.,:;=?&#%]")
#let atelier-breakable(s) = {
  s.matches(atelier-break-piece).map(m => raw(m.text)).join(hide(sym.zws))
}

// Answer a highlighted token in the colour of its class on the current
// surface. Each colour is held at 4.5:1 on that surface by the Lua filter.
// - name: name of the token function, such as "KeywordTok".
// - s: text of the token.
#let atelier-tok(name, s) = context {
  let ink = atelier-line-ink.get()
  let style = atelier-highlighting.at(atelier-code-scope.get()).at(name, default: none)
  if ink != none {
    text(fill: ink, atelier-breakable(s))
  } else if style == none {
    atelier-breakable(s)
  } else {
    let token = text(fill: style.fill, weight: style.weight, style: style.style, atelier-breakable(s))
    if style.underline { underline(token) } else { token }
  }
}

#let AlertTok(s) = atelier-tok("AlertTok", s)
#let AnnotationTok(s) = atelier-tok("AnnotationTok", s)
#let AttributeTok(s) = atelier-tok("AttributeTok", s)
#let BaseNTok(s) = atelier-tok("BaseNTok", s)
#let BuiltInTok(s) = atelier-tok("BuiltInTok", s)
#let CharTok(s) = atelier-tok("CharTok", s)
#let CommentTok(s) = atelier-tok("CommentTok", s)
#let CommentVarTok(s) = atelier-tok("CommentVarTok", s)
#let ConstantTok(s) = atelier-tok("ConstantTok", s)
#let ControlFlowTok(s) = atelier-tok("ControlFlowTok", s)
#let DataTypeTok(s) = atelier-tok("DataTypeTok", s)
#let DecValTok(s) = atelier-tok("DecValTok", s)
#let DocumentationTok(s) = atelier-tok("DocumentationTok", s)
#let ErrorTok(s) = atelier-tok("ErrorTok", s)
#let ExtensionTok(s) = atelier-tok("ExtensionTok", s)
#let FloatTok(s) = atelier-tok("FloatTok", s)
#let FunctionTok(s) = atelier-tok("FunctionTok", s)
#let ImportTok(s) = atelier-tok("ImportTok", s)
#let InformationTok(s) = atelier-tok("InformationTok", s)
#let KeywordTok(s) = atelier-tok("KeywordTok", s)
#let NormalTok(s) = atelier-tok("NormalTok", s)
#let OperatorTok(s) = atelier-tok("OperatorTok", s)
#let OtherTok(s) = atelier-tok("OtherTok", s)
#let PreprocessorTok(s) = atelier-tok("PreprocessorTok", s)
#let RegionMarkerTok(s) = atelier-tok("RegionMarkerTok", s)
#let SpecialCharTok(s) = atelier-tok("SpecialCharTok", s)
#let SpecialStringTok(s) = atelier-tok("SpecialStringTok", s)
#let StringTok(s) = atelier-tok("StringTok", s)
#let VariableTok(s) = atelier-tok("VariableTok", s)
#let VerbatimStringTok(s) = atelier-tok("VerbatimStringTok", s)
#let WarningTok(s) = atelier-tok("WarningTok", s)

// Answer the box of inline code: the strong surface, as in HTML.
// - body: the code.
#let atelier-inline-box(body) = box(
  fill: atelier-colour("surface-strong"),
  inset: (x: 0.3em, y: 0pt),
  outset: (y: 0.25em),
  radius: calc.min(atelier-radius, 3pt),
  // A brand colour for inline code makes Quarto highlight every inline code,
  // which draws a second box inside this one.
  {
    show highlight: it => it.body
    body
  },
)

// Answer inline code with no language: the code ink in the inline box.
// - s: the code.
#let atelier-inline-code(s) = atelier-inline-box(text(fill: atelier-colour("code-ink"), raw(s)))

// Answer the code-window theme of a surface: the code block surface and its
// border on the page, or the terminal colours.
// - scope: `page` or `terminal`.
#let atelier-code-window-theme(scope) = {
  let page = scope == "page"
  let surface = atelier-colour(if page { "surface" } else { "terminal-bg" })
  (
    radius: atelier-radius,
    stroke-thickness: 0.75pt,
    stroke-dash: if atelier-preset == "terminal" and page { "dashed" } else { none },
    fill: surface,
    surface: atelier-colour(if page { "surface-strong" } else { "terminal-highlight" }),
    border: atelier-colour(if page { "code-border" } else { "terminal-border" }),
    label: atelier-colour(if page { "muted" } else { "terminal-muted" }),
    muted: atelier-colour(if page { "muted" } else { "terminal-muted" }),
    traffic-light-size: 0.7em,
    traffic-light-gap: 0.35em,
    traffic-light-colours: if page {
      (rgb("#ff5f56"), rgb("#ffbd2e"), rgb("#27c93f"))
    } else {
      (atelier-colour("terminal-dot"),) * 3
    },
  )
}

// Answer one source line of a terminal block. A prompt line takes the prompt
// mark in the prompt colour and the command ink, a line that continues a
// command takes the command ink, and any other line is output in the muted
// ink. No token colours show in the line. Quarto gives its highlighter no line
// number, so `atelier-terminal-skylighting` passes the number here.
// - number: the number of the line.
// - line: the highlighted line.
#let atelier-terminal-line(number, line) = context {
  let terminal = atelier-terminal-lines.get()
  if terminal == none {
    line
  } else {
    let prompt = number in terminal.prompts
    let command = prompt or number in terminal.continuations
    if prompt {
      text(fill: atelier-colour("terminal-prompt"), raw("$$ "))
    }
    atelier-line-ink.update(atelier-colour(if command { "terminal-fg" } else { "terminal-muted" }))
    line
    atelier-line-ink.update(none)
  }
}

// Answer the Pandoc highlighter with each line passed through
// `atelier-terminal-line`. The call of a terminal block shadows `Skylighting`
// with it for the block only. Skylighting writes `Skylighting` for a document
// to style, and passes it the lines as one array, so the wrapper gives each
// line its number.
// Remove when: never.
// - original: the `Skylighting` function of Quarto.
#let atelier-terminal-skylighting(original) = (..args) => {
  let positional = args.pos()
  original(
    ..args.named(),
    ..positional.slice(0, -1),
    positional.last().enumerate().map(((index, line)) => atelier-terminal-line(index + 1, line)),
  )
}

// Answer a terminal: the code block in the terminal colours.
// - prompts: the numbers of the lines that had a dollar prompt.
// - continuations: the numbers of the lines that continue a command.
// - body: the code block.
#let atelier-terminal(prompts, continuations, body) = {
  atelier-code-scope.update("terminal")
  atelier-terminal-lines.update((prompts: prompts, continuations: continuations))
  state("code-window-theme").update(theme => theme + atelier-code-window-theme("terminal"))
  body
  atelier-terminal-lines.update(none)
  state("code-window-theme").update(theme => theme + atelier-code-window-theme("page"))
  atelier-code-scope.update("page")
}

// Glyph of the icon of each callout type. The check of tip is drawn, as some
// fonts have no check mark.
#let atelier-callout-glyphs = (note: "i", tip: none, warning: "!", important: "!!", caution: "?")

// Answer the drawn check mark of the tip icon.
// - size: side of the icon.
// - paint: colour of the mark.
#let atelier-callout-check(size, paint) = curve(
  stroke: (paint: paint, thickness: size * 0.12, cap: "round", join: "round"),
  curve.move((size * 0.27, size * 0.52)),
  curve.line((size * 0.43, size * 0.68)),
  curve.line((size * 0.74, size * 0.34)),
)

// Answer the icon of a callout: a ring in the label ink with the glyph in
// it, centred on the capitals of the label. The glyph is placed in the ring,
// so the ring box has no text baseline; it is shifted down by half of what
// its side exceeds the cap height of the label font. It is an artefact: the
// label names the type.
// - type: callout type.
// - ink: colour of the ring and the glyph.
// - size: side of the icon.
#let atelier-callout-icon(type, ink, size) = context {
  let cap = measure(text(top-edge: "cap-height", bottom-edge: "baseline", "H")).height
  let glyph = atelier-callout-glyphs.at(type)
  // The tick is drawn in the coordinates of the ring, so it is placed at the
  // top left. A glyph box spans the cap band and the advance of the glyph,
  // so it is centred; tracking would widen one side only.
  let mark = if glyph == none {
    place(top + left, atelier-callout-check(size, ink))
  } else {
    place(center + horizon, text(fill: ink, size: size * 0.6, weight: "black", top-edge: "cap-height", bottom-edge: "baseline", glyph))
  }
  let ring = box(width: size, height: size, radius: 50%, stroke: 1pt + ink, mark)
  box(baseline: (size - cap) / 2, pdf.artifact(ring))
}

// Answer the label of a callout: the icon, then the title in upper case, in
// the ink of the type.
// - type: callout type.
// - title: title of the callout.
// - icon: true to show the icon.
#let atelier-callout-label(type, title, icon) = {
  let ink = atelier-colour("callout-" + type + "-ink")
  set text(size: 0.76em, fill: ink, weight: "bold")
  set par(first-line-indent: 0pt, hanging-indent: 0pt)
  if icon {
    atelier-callout-icon(type, ink, 1.3em)
    h(0.4em)
  }
  text(tracking: 0.06em, upper(title))
}

// Answer a callout: an outline in the border colour of the type, with the
// label set into the top border on the page background, so the border breaks
// behind it. A minimal callout, or a simple one with no icon, is dashed. In
// the terminal preset the frame is dashed and its start side is a solid bar
// one character wide, as in HTML.
// - spec: type, appearance, titled, title, body and icon.
#let atelier-callout-box(spec) = {
  let type = spec.type
  let edge = atelier-colour("callout-" + type + "-border")
  let minimal = spec.appearance == "minimal"
  let terminal = atelier-preset == "terminal"
  let label = if minimal and not spec.titled { none } else {
    atelier-callout-label(type, spec.title, spec.icon and not minimal)
  }
  let body = if spec.body != none {
    set text(fill: atelier-colour("fg"))
    spec.body
  }
  let line = (paint: edge, thickness: atelier-frame-width, dash: if minimal or terminal { "dashed" } else { none })
  // The room above the body follows the height of the label, which can take
  // two lines.
  layout(size => context {
    let tag = if label != none {
      box(fill: atelier-colour("bg"), inset: (x: 0.45em), label)
    }
    let height = if tag == none { 0pt } else { measure(tag, width: size.width - 2em).height }
    let room = if tag == none { 0.8em.to-absolute() } else { calc.max(1.15em.to-absolute(), height / 2 + 0.7em.to-absolute()) }
    let frame = block(
      width: 100%,
      inset: (top: room, x: 1em, bottom: 0.8em),
      radius: atelier-radius,
      stroke: if terminal { (top: line, right: line, bottom: line) } else { line },
      {
        if tag != none {
          place(top + left, dx: -0.65em, dy: -room - height / 2, block(width: size.width - 2em, tag))
        }
        body
      },
    )
    pad(top: calc.max(0.45em.to-absolute(), height / 2 - 0.2em.to-absolute()), if terminal {
      grid(columns: (0.6em, 1fr), fill: (x, y) => if x == 0 { edge }, pdf.artifact[], frame)
    } else {
      frame
    })
  })
}

// Quarto's callout call, in the Atelier look, from the specification that
// the common callout reader takes from the marker in the body.
#let callout = kit-callout-with(atelier-callout-box)

// Answer a cross-referenced callout: the callout with the supplement and the
// number before its title, as Quarto's own show rule does.
// - it: the figure of the callout.
#let atelier-callout-figure(it) = {
  let spec = kit-find-callout(it.body)
  if spec == none { return it }
  let number = it.counter.display(it.numbering)
  let title = if spec.titled and spec.title != none { [#it.supplement #number: #spec.title] } else { [#it.supplement #number] }
  align(left, atelier-callout-box(spec + (title: title, titled: true)))
}

// Answer the body of a quote with its attribution, with the last paragraph
// and the attribution on the same page.
// - body: the body of the quote.
// - attribution: the attribution of the quote.
#let atelier-quote-body(body, attribution) = {
  let children = if body.func() == [].func() { body.children } else { (body,) }
  let end = children.len()
  while end > 0 and children.at(end - 1).func() in (parbreak, [ ].func()) { end -= 1 }
  let last = range(end).rev().find(i => children.at(i).func() == parbreak)
  let start = if last == none { 0 } else { last + 1 }
  if last != none { children.slice(0, last).join() }
  block(breakable: false, {
    children.slice(start, end).join()
    block(above: 0.6em, text(size: 0.9em, [— #attribution]))
  })
}

// Answer a block quote: the muted text after a bar in the accent mark colour.
// - it: the quote.
#let atelier-quote(it) = {
  if not it.block { return it }
  block(
    above: 1.2em,
    below: 1.2em,
    inset: (left: 1.2em, y: 0.2em),
    stroke: (left: 0.2em + atelier-colour("accent-mark")),
    {
      set text(fill: atelier-colour("muted"))
      if it.attribution == none { it.body } else { atelier-quote-body(it.body, it.attribution) }
    },
  )
}

// Quarto gives a Mermaid image, and other images, a fixed width that can be
// wider than the column, so this rule scales such an image down to the column.
// Upstream: https://github.com/quarto-dev/quarto-cli/issues/8543
// Remove when: the minimum Quarto version includes the fix.
// - it: the image.
#let atelier-image-fit(it) = {
  let fixed = type(it.width) == length or type(it.width) == relative and it.width.ratio == 0%
  if not fixed { return it }
  layout(size => {
    let width = measure(it).width
    if width <= size.width { it } else { scale(size.width / width * 100%, reflow: true, it) }
  })
}

#let atelier-theorem-kinds = ("theorem", "lemma", "corollary", "proposition", "conjecture", "definition", "example", "exercise", "algorithm")
#let atelier-proof-kinds = ("proof", "remark", "solution")

// Answer a theorem or proof figure with its title in a colour. The title is
// the first strong (theorem) or emphasis (proof) of the figure body, so the
// strong and emphasised words of the body keep their own ink.
// - it: the figure.
// - kind: `strong` or `emph`.
// - fill: the colour of the title.
#let atelier-title-ink(it, kind, fill) = {
  let children = if it.body.has("children") { it.body.children } else { (it.body,) }
  let title = children.find(child => child.func() == kind)
  if title == none {
    it
  } else {
    show kind.where(body: title.body): set text(fill: fill)
    it
  }
}

// Answer a marker of the terminal decoration: text in a colour, as an artefact.
// - mark: the text of the marker.
// - ink: name of the colour token.
#let atelier-terminal-mark(mark, ink) = pdf.artifact(text(fill: atelier-colour(ink), mark))

// Answer a heading of Typst level 1 or 2 with its marker before it and its
// dashed rule under it. The marker sits next to the heading, not in its body, so
// the outline, the bookmarks and the running header do not hold it. The size
// of the marker is the default size of the heading.
// - it: the heading.
#let atelier-terminal-heading(it) = {
  let size = if it.level == 1 { 1.4em } else { 1.2em }
  // Quarto moves each heading of a document with a title up one level, so the
  // marker has one `#` more than the Typst level.
  let marker = range(it.level + 1).map(_ => "#").join() + " "
  block(above: 1.4em, below: 0.9em, width: 100%, {
    grid(
      columns: (auto, 1fr),
      column-gutter: 0pt,
      atelier-terminal-mark(text(size: size, weight: "bold", marker), "muted"),
      it,
    )
    v(0.35em, weak: true)
    pdf.artifact(line(length: 100%, stroke: (paint: atelier-colour("border"), thickness: 0.75pt, dash: "dashed")))
  })
}

// Answer a heading, with the terminal decoration when it is on.
// - it: the heading.
#let atelier-terminal-chapter(it) = if atelier-terminal-decoration { atelier-terminal-heading(it) } else { it }

// Style the elements of a document with the tokens.
// - body: the content of the document.
#let atelier-elements(body) = {
  state("code-window-theme").update(theme => theme + atelier-code-window-theme("page"))
  show raw.where(block: true): set block(
    fill: atelier-colour("surface"),
    stroke: 0.75pt + atelier-colour("code-border"),
    radius: atelier-radius,
    inset: 8pt,
    width: 100%,
  )
  show quote: atelier-quote
  show image: atelier-image-fit
  show heading.where(level: 2): atelier-terminal-chapter
  set list(marker: ([•], [–]))
  set list(marker: atelier-terminal-mark("-", "accent-ink")) if atelier-terminal-decoration
  show figure: it => {
    if type(it.kind) != str {
      it
    } else if it.kind.starts-with("quarto-callout-") {
      atelier-callout-figure(it)
    } else if it.kind in atelier-theorem-kinds {
      atelier-title-ink(it, strong, atelier-colour("accent-text"))
    } else if it.kind in atelier-proof-kinds {
      atelier-title-ink(it, emph, atelier-colour("muted"))
    } else {
      it
    }
  }
  show figure.caption: set text(fill: atelier-colour("muted"))
  set table(
    stroke: (x, y) => (top: if y == 0 { 0.75pt + atelier-colour("border") }, bottom: 0.75pt + atelier-colour("border")),
    inset: (x: 0.7em, y: 0.5em),
  )
  set table.hline(stroke: 1.25pt + atelier-colour("control-border"))
  // Only a header row is bold: a table with no header starts with data.
  show table: it => if it.children.any(child => child.func() == table.header) {
    show table.cell.where(y: 0): set text(weight: "bold")
    it
  } else {
    it
  }
  set highlight(fill: atelier-colour("accent-soft"))
  show highlight.where(fill: atelier-colour("accent-soft")): set text(fill: atelier-colour("fg"))
  set line(stroke: 0.75pt + atelier-colour("border"))
  set footnote.entry(separator: line(length: 30%, stroke: 0.75pt + atelier-colour("border")))
  show footnote.entry: set text(fill: atelier-colour("fg"))
  show terms.item: it => {
    block(above: 0.9em, below: 0.35em, sticky: true, text(weight: "bold", it.term))
    block(above: 0.35em, below: 0.9em, inset: (left: 0.9em, y: 0.1em), stroke: (left: 2pt + atelier-colour("border")), it.description)
  }
  body
}
