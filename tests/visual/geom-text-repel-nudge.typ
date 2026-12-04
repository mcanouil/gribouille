// Visual: `repel: true` keeps a mapped nudge as the label start and keeps the
// connector with its arrow. The label sits up and to the left of the last
// point in both panels, and an arrow runs from the label to that point.

#import "../../lib.typ": (
  aes, arrow, geom-point, geom-text, labels, plot, scale-continuous, scales,
)

#set page(width: auto, height: auto, margin: 5pt)

#let pts = ((x: 1, y: 1), (x: 5, y: 3), (x: 9, y: 2))
#let lab = ((x: 9, y: 2, label: "nudged label"),)
#let panel(repel) = plot(
  data: pts,
  mapping: aes(x: "x", y: "y"),
  layers: (
    geom-point(),
    geom-text(
      data: lab,
      mapping: aes(x: "x", y: "y", label: "label", nudge-x: -3, nudge-y: 2),
      segment: true,
      arrow: arrow(),
      repel: repel,
    ),
  ),
  scales: scales(y: scale-continuous(limits: (0, 6))),
  labels: labels(title: "repel: " + repr(repel)),
  width: 6cm,
  height: 4cm,
)

#grid(
  columns: 2,
  gutter: 6pt,
  panel(false), panel(true),
)
