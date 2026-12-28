// Typst elements for PDF/UA-1
// Artefacts for decoration, the task box with an alternative text that gives
// its state, which replaces the ballot box glyphs that the fonts lack, and the
// reader of the callout call.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

// Mark content as an artefact, which assistive technology skips.
// PDF/UA-1 forbids a link in an artefact, so a link shows as its text.
// - body: the content.
#let kit-artefact(body) = pdf.artifact({
  show link: it => it.body
  body
})

// Space between the box of a task and its text.
#let kit-task-gap = 0.35em

// Settings of the task lists, innermost last: `size` and `radius` of the box.
#let kit-task-stack = state("kit-task-stack", ((size: 0.8em, radius: 2pt),))

// Answer the box of a task: a box in the muted colour, or a box in the accent
// colour with a check, drawn as an image whose alternative text gives the
// state.
// - state: true when the task is done.
// - alt: alternative text of the state, for example "Done".
// - size: height of the box; auto takes the setting of the task list.
// - radius: corner radius of the box; auto takes the setting of the task list.
#let kit-task(state, alt, size: auto, radius: auto) = context {
  let current = kit-task-stack.get().last()
  let size = if size == auto { current.size } else { size }
  let radius = if radius == auto { current.radius } else { radius }
  let accent = kit-tokens.at("accent", default: text.fill)
  let muted = kit-tokens.at("muted", default: text.fill)
  let paper = kit-tokens.at("paper", default: if type(page.fill) == color { page.fill } else { white })
  let edge = if state { accent } else { muted }
  let fill = if state { accent.to-hex() } else { "none" }
  let rx = calc.min(radius.to-absolute() / size.to-absolute() * 16, 7)
  let check = if state {
    "<path d='M4.3 8.4 6.9 11 11.7 5.4' fill='none' stroke='" + paper.to-hex() + "' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'/>"
  } else { "" }
  let svg = (
    "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'>"
      + "<rect x='1' y='1' width='14' height='14' rx='" + str(rx) + "' fill='" + fill + "' stroke='" + edge.to-hex() + "' stroke-width='1.5'/>"
      + check
      + "</svg>"
  )
  box(baseline: 0.1em, image(bytes(svg), format: "svg", height: size, alt: alt))
}

// A task list: no bullet, the box of each task at the start of the line.
// A wrapped line starts under the first word of its task. A list inside a task
// has the bullets and the indents of a list outside of it.
// - items: the list, with a kit-task() call, then `h(kit-task-gap)`, at the
//   start of each task.
// - settings: `size` and `radius` of the boxes of this list.
#let kit-task-list(items, settings: (:)) = {
  kit-task-stack.update(stack => stack + (stack.last() + settings,))
  context {
    let outer = (marker: list.marker, indent: list.indent, body-indent: list.body-indent)
    let hang = kit-task-stack.get().last().size.to-absolute() + kit-task-gap.to-absolute()
    let children = if items.has("children") { items.children } else { (items,) }
    set list(marker: none, indent: 0pt, body-indent: hang)
    for child in children {
      if child.func() == list.item {
        list.item({
          set list(..outer)
          h(-hang)
          child.body
        })
      } else { child }
    }
  }
  kit-task-stack.update(stack => stack.slice(0, -1))
}

// Answer a table whose columns take the width of their content, fitted to the
// text column: as it is when it fits, else with a smaller padding and smaller
// text, down to the smallest size. A table that does not fit at that size goes
// into `wide`, when the type has a margin column to use, else stays at that
// size and breaks its long words. A table with widths of its own
// (`tbl-colwidths`) stays as it is.
// - body: a block that holds one table.
// - wide: function that widens a block into the margin column, or none.
// - compact-inset-x: horizontal padding of a cell of a table that does not fit.
// - min-size: smallest text size.
#let kit-fit-table(body, wide: none, compact-inset-x: 0.35em, min-size: 8pt) = {
  let it = if body.func() == table { body } else if body.has("children") {
    body.children.find(c => c.func() == table)
  }
  if it == none { return body }
  let columns = it.at("columns", default: auto)
  if type(columns) == array and columns.any(c => c != auto) { return body }
  layout(size => {
    if measure(it).width <= size.width { return it }
    let compact = {
      set table(inset: (x: compact-inset-x, y: 0.5em))
      it
    }
    let scale = size.width / measure(compact).width
    let floor = min-size / text.size
    if scale >= floor {
      set text(size: scale * 1em)
      compact
    } else if wide != none {
      wide(kit-fit-table(body, compact-inset-x: compact-inset-x, min-size: min-size))
    } else {
      set text(size: floor * 1em, hyphenate: true)
      compact
    }
  })
}

// Keep the text and the equations of a document inside the text block. Typst
// breaks a word only where it can hyphenate it, so a string of 40 characters or
// more can break after any of them. A block equation that would touch its
// number takes smaller text, down to the smallest size.
// - body: the content of the document.
// - min-size: smallest text size of an equation.
// Usage: `#show: kit-fit-body`.
#let kit-fit-body(body, min-size: 6pt) = {
  show regex("[^\s\u{200B}]{40,}"): it => it.text.clusters().join(sym.zws)
  show math.equation.where(block: true): it => {
    if it.numbering == none { return it }
    layout(size => {
      let equation = measure(math.equation(block: true, numbering: none, it.body)).width
      let number = measure(numbering(it.numbering, ..counter(math.equation).get())).width
      let needed = equation + 2 * (number + 1em.to-absolute())
      set text(size: calc.max(size.width / needed, min-size / text.size) * 1em) if needed > size.width
      it
    })
  }
  body
}

// Answer the specification of a callout: type, appearance, titled, title,
// body and icon. A callout is titled when Quarto passes a title that is not
// empty.
// - body, title, icon, kind, appearance: as Quarto passes them to callout().
#let kit-callout-spec(body, title, icon, kind, appearance) = {
  let titled = title != none and title != []
  let kind = if kind == "none" { "note" } else { kind }
  (
    type: kind,
    appearance: appearance,
    titled: titled,
    title: if title == none { upper(kind.first()) + kind.slice(1) } else { title },
    body: body,
    icon: icon != none,
  )
}

// Answer a function that replaces the callout() of Quarto: it reads the
// specification, puts it in front of the callout as metadata for the
// cross-reference show rule, and draws the callout. The colours that Quarto
// passes are not used.
// - draw: function that takes the specification and answers the callout.
// Usage: `#let callout = kit-callout-with(spec => my-callout-box(spec))`.
#let kit-callout-with(draw) = (body: [], title: none, background_color: none, icon: none, icon_color: none, body_background_color: none, kind: "none", appearance: "default", ..args) => {
  let spec = kit-callout-spec(body, title, icon, kind, appearance)
  metadata((kit-callout-spec: spec))
  draw(spec)
}

// Answer the specification of the callout in content, or none.
// - it: content.
#let kit-find-callout(it) = {
  if type(it) != content { return none }
  if it.func() == metadata and type(it.value) == dictionary and "kit-callout-spec" in it.value {
    return it.value.at("kit-callout-spec")
  }
  if it.has("children") {
    for child in it.children {
      let found = kit-find-callout(child)
      if found != none { return found }
    }
  }
  if it.has("body") { return kit-find-callout(it.body) }
  if it.has("child") { return kit-find-callout(it.child) }
  none
}
