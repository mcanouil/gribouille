// Visual: `repel: true` keeps every label inside the panel.
//
// Each panel has a stack of points on its top and bottom edges and a point on
// its left and right edges, each with a long label. With `repel: false`, the
// labels sit on their points and the edge labels are cut by the panel. With
// `repel: true`, every label box stays whole inside the panel, so all twelve
// labels show.

#import "../../lib.typ": *

#set page(width: auto, height: auto, margin: 5pt)

#let pts = (
  range(5).map(i => (x: 5, y: 10 - i * 0.05, label: "top label " + str(i)))
    + range(5).map(i => (x: 5, y: i * 0.05, label: "bottom label " + str(i)))
    + (
      (x: 0, y: 5, label: "left edge label"),
      (x: 10, y: 5, label: "right edge label"),
    )
)

#let panel(repel) = plot(
  data: pts,
  mapping: aes(x: "x", y: "y", label: "label"),
  layers: (geom-point(), geom-text(repel: repel)),
  scales: scales(
    x: scale-continuous(expand: none),
    y: scale-continuous(expand: none),
  ),
  labels: labels(title: "repel: " + repr(repel)),
  width: 6cm,
  height: 5cm,
)

#grid(
  columns: 2,
  gutter: 6pt,
  panel(false), panel(true),
)
