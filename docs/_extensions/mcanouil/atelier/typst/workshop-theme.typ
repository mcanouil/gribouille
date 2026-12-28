// Atelier - Typst workshop theme
// The Atelier look of the common workshop blocks of `_vendor/quarto-kit/workshop.typ`:
// the head colours of each kind, the Bootstrap icon before the title, the
// duration pill in the monospace font, and the block geometry of the preset.
// The icons and the list boxes only decorate, so they are artefacts: the title
// names the block.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

// Answer the icon of a block, in the colour of its head: the Bootstrap Icons
// paths of `icons.lua`, which `atelier-typst-data` holds in `atelier-icons`.
// - kind: `prerequisites`, `objectives`, `checkpoint` or `exercise`.
// - ink: colour of the icon.
#let atelier-ws-icon(kind, ink) = {
  let paths = atelier-icons.at(atelier-block-icons.at(kind)).map(path => {
    let rule = if path.evenodd { " fill-rule=\"evenodd\"" } else { "" }
    "<path" + rule + " d=\"" + path.d + "\"/>"
  })
  let svg = (
    "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 16 16\" fill=\"" + ink.to-hex() + "\">",
    ..paths,
    "</svg>",
  ).join()
  box(baseline: 0.15em, pdf.artifact(image(bytes(svg), format: "svg", height: 1em, alt: none)))
}

#let atelier-document-fonts = state("atelier-document-fonts", (base: none, headings: none, monospace: none))

// Answer the duration of a block, in a pill, in the monospace font.
// - time: the duration text.
// - ink: colour of the pill.
#let atelier-ws-time(time, ink) = context {
  let monospace = atelier-document-fonts.get().monospace
  set text(font: monospace) if monospace != none
  box(inset: (x: 0.45em, y: 0.25em), radius: 99pt, stroke: 0.75pt + ink, text(fill: ink, size: 0.8em, weight: "medium", time))
}

// The theme of the workshop blocks, which `atelier-workshop.lua` names in
// each `kit-ws-block` and `kit-ws-objectives` call.
#let atelier-ws-theme = (
  style: (
    prerequisites: (fill: atelier-colour("surface-strong"), ink: atelier-colour("fg"), edge: atelier-colour("border")),
    objectives: (fill: atelier-colour("accent-soft"), ink: atelier-colour("accent-ink"), edge: atelier-colour("border")),
    checkpoint: (fill: none, ink: atelier-colour("callout-tip-ink"), edge: atelier-colour("callout-tip-border")),
    exercise: (fill: atelier-colour("workshop-bar-bg"), ink: atelier-colour("workshop-bar-fg"), edge: atelier-colour("border")),
    answer: (fill: none, ink: atelier-colour("accent-ink"), edge: atelier-colour("control-border")),
  ),
  mark: (kind, ink) => if kind != "answer" { atelier-ws-icon(kind, ink) },
  time: atelier-ws-time,
  radius: atelier-geometry.at("block-radius"),
  bar: atelier-geometry.at("checkpoint-bar"),
  gutter: 0.6em,
  body-size: 0.95em,
  objective-radius: calc.min(atelier-radius, 2pt),
  objective-edge: atelier-colour("control-border"),
)
