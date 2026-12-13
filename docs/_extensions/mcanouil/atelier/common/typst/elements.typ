// Typst elements for PDF/UA-1
// Artefacts for decoration, the task box with an alternative text that gives
// its state, which replaces the ballot box glyphs that the fonts lack, and the
// reader of the callout type marker.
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
// - items: the list, with a kit-task() call at the start of each task.
// - settings: `size` and `radius` of the boxes of this list.
#let kit-task-list(items, settings: (:)) = {
  kit-task-stack.update(stack => stack + (stack.last() + settings,))
  {
    set list(marker: none, indent: 0pt, body-indent: 0pt)
    items
  }
  kit-task-stack.update(stack => stack.slice(0, -1))
}

// The Typst `callout()` call of Quarto carries no type and no appearance, so
// the Lua filter writes a marker as the first block of each callout body, and
// these functions read it.
// Upstream: https://github.com/quarto-dev/quarto-cli/issues/15414
// Remove when: the minimum Quarto version includes the fix.

// Answer whether content is a callout marker.
// - it: content.
#let kit-is-callout-marker(it) = it.func() == metadata and type(it.value) == dictionary and "kit-callout" in it.value

// Answer the marker of a callout body and the body without it, with no
// leading or trailing space or paragraph break. The body is none when
// nothing is left.
// - body: the body as Quarto passes it.
#let kit-callout-split(body) = {
  let children = if body.has("children") { body.children } else { (body,) }
  let marker = children.find(kit-is-callout-marker)
  let rest = children.filter(child => not kit-is-callout-marker(child))
  let blank = ([ ].func(), parbreak)
  while rest.len() > 0 and rest.first().func() in blank {
    rest = rest.slice(1)
  }
  while rest.len() > 0 and rest.last().func() in blank {
    rest = rest.slice(0, -1)
  }
  (marker: if marker == none { none } else { marker.value }, body: if rest.len() == 0 { none } else { rest.join() })
}

// Answer the specification of a callout: type, appearance, titled, title,
// body and icon. A body with no marker is a note. Quarto turns a minimal
// callout into a simple one with no icon, so a simple callout with no icon
// is minimal.
// - body, title, icon: as Quarto passes them to callout().
#let kit-callout-spec(body, title, icon) = {
  let parts = kit-callout-split(body)
  let marker = if parts.marker == none { (kit-callout: "note", appearance: "default", titled: true) } else { parts.marker }
  let kind = marker.at("kit-callout")
  let minimal = marker.appearance == "minimal" or (marker.appearance == "simple" and icon == none)
  (
    type: kind,
    appearance: if minimal { "minimal" } else { marker.appearance },
    titled: marker.titled,
    title: if title == none { upper(kind.first()) + kind.slice(1) } else { title },
    body: parts.body,
    icon: icon != none,
  )
}

// Answer a function that replaces the callout() of Quarto: it reads the
// specification, puts it in front of the callout as metadata for the
// cross-reference show rule, and draws the callout. The colours that Quarto
// passes are not used.
// - draw: function that takes the specification and answers the callout.
// Usage: `#let callout = kit-callout-with(spec => my-callout-box(spec))`.
#let kit-callout-with(draw) = (body: [], title: none, background_color: none, icon: none, icon_color: none, body_background_color: none, ..args) => {
  let spec = kit-callout-spec(body, title, icon)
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
