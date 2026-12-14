// Typst corner motifs
// Draws the shapes of a motif, which `motifs.lua` writes as a Typst array of
// dictionaries, for the top right corner of a 100 by 100 view box, and
// answers how far the shapes reach into a band of text. A motif only
// decorates, so it is an artefact.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

#let kit-quarter-control = 0.5523

// Answer a corner motif, placed flush in its corner and tagged as an artefact.
// Place it in the page background or in a box of its size.
// - name: motif name, for the messages.
// - shapes: array of shapes, each with kind (`rect`, `quarter`, `circle` or
//   `polygon`), x, y, size, r or points, and opacity.
// - colour: one colour for every shape, or auto for the tokens: a gradient of
//   accent-high, accent and accent-low on polygons, accent on rectangles on a
//   light surface, and accent-high on the other shapes and on a dark surface.
// - size: side of the square motif.
// - corner: corner of the motif; the drawing is mirrored for the left and bottom corners.
// - dx, dy: offset from the corner.
// - dark: true on a dark surface; auto follows kit-scheme.
// - strength: factor of every opacity; auto is 1 on a dark surface and 0.85 on a light one.
#let kit-motif(name, shapes, colour, size, corner: top + right, dx: 0pt, dy: 0pt, dark: auto, strength: auto) = {
  assert(type(shapes) == array and shapes.len() > 0, message: "the motif \"" + name + "\" has no shapes.")
  let on-dark = if dark == auto { kit-scheme == "dark" } else { dark }
  let factor = if strength != auto { strength } else if on-dark { 1 } else { 0.85 }
  let unit = size / 100
  let shade(paint, opacity) = paint.transparentize(100% - opacity * factor * 100%)
  let token-paint(kind) = if kind == "rect" and not on-dark { kit-surface-at("accent") } else { kit-surface-at("accent-high") }
  let draw(shape) = {
    let o = shape.opacity
    if shape.kind == "polygon" {
      let fill = if colour != auto { shade(colour, o) } else {
        gradient.linear(
          (shade(kit-surface-at("accent-high"), o), 0%),
          (shade(kit-surface-at("accent"), o), 55%),
          (shade(kit-surface-at("accent-low"), o), 100%),
          angle: 45deg,
        )
      }
      place(top + left, polygon(fill: fill, stroke: none, ..shape.points.chunks(2).map(((x, y)) => (x * unit, y * unit))))
    } else {
      let fill = shade(if colour != auto { colour } else { token-paint(shape.kind) }, o)
      let (x, y) = (shape.x * unit, shape.y * unit)
      if shape.kind == "rect" {
        place(top + left, dx: x, dy: y, rect(width: shape.size * unit, height: shape.size * unit, stroke: none, fill: fill))
      } else if shape.kind == "quarter" {
        let r = shape.r * unit
        let k = kit-quarter-control * r
        place(top + left, curve(
          fill: fill,
          stroke: none,
          curve.move((x, y - r)),
          curve.cubic((x + k, y - r), (x + r, y - k), (x + r, y)),
          curve.line((x, y)),
          curve.close(mode: "straight"),
        ))
      } else if shape.kind == "circle" {
        let r = shape.r * unit
        place(top + left, dx: x - r, dy: y - r, circle(radius: r, stroke: none, fill: fill))
      } else {
        panic("the motif \"" + name + "\" has a shape of unknown kind \"" + shape.kind + "\".")
      }
    }
  }
  let drawing = box(width: size, height: size, shapes.map(draw).join())
  let flipped = scale(
    x: if corner.x == left { -100% } else { 100% },
    y: if corner.y == bottom { -100% } else { 100% },
    drawing,
  )
  pdf.artifact(place(corner, dx: dx, dy: dy, flipped))
}

// Answer the least x of a shape inside a band, or none when the shape is not in it.
// - shape: one shape, see kit-motif().
// - from, to: top and bottom of the band, in view box units.
#let kit-motif-left(shape, from, to) = {
  if shape.kind == "rect" {
    if shape.y < to and shape.y + shape.size > from { shape.x }
  } else if shape.kind == "quarter" {
    if shape.y - shape.r < to and shape.y > from { shape.x }
  } else if shape.kind == "circle" {
    let gap = if from <= shape.y and shape.y <= to { 0 } else { calc.min(calc.abs(from - shape.y), calc.abs(to - shape.y)) }
    if gap < shape.r { shape.x - calc.sqrt(shape.r * shape.r - gap * gap) }
  } else {
    let corners = shape.points.chunks(2)
    let xs = ()
    for (i, (x1, y1)) in corners.enumerate() {
      let (x2, y2) = corners.at(calc.rem(i + 1, corners.len()))
      if from <= y1 and y1 <= to { xs.push(x1) }
      for edge in (from, to) {
        if y1 != y2 and (edge - y1) * (edge - y2) <= 0 { xs.push(x1 + (x2 - x1) * (edge - y1) / (y2 - y1)) }
      }
    }
    if xs.len() > 0 { calc.min(..xs) }
  }
}

// Answer, per line band, the free width: the distance from the left edge of
// the view box to the first shape in the band, or 100 when no shape is in it.
// - shapes: the shapes of the motif, see kit-motif().
// - lines: array of (top, bottom) bands, in view box units from the top edge.
#let kit-motif-clearance(shapes, lines) = lines.map(((from, to)) => {
  let free = 100
  for shape in shapes {
    let left = kit-motif-left(shape, from, to)
    if left != none and left < free { free = left }
  }
  calc.max(0, free)
})

// Answer how far from the right edge of a motif of side `size`, flush in the
// top right corner, the shapes reach in a band of the page, plus a gap, or
// 0pt when no shape is in the band.
// - shapes: the shapes of the motif, see kit-motif().
// - size: side of the square motif.
// - top, bottom: top and bottom of the band, from the top edge of the motif.
// - gap: space between the shapes and the text.
#let kit-motif-inset(shapes, size, top, bottom, gap: 2mm) = {
  let unit = size / 100
  let free = kit-motif-clearance(shapes, ((top / unit, bottom / unit),)).first()
  if free >= 100 { 0pt } else { (100 - free) * unit + gap }
}
