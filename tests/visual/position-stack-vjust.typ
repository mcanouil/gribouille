// `position-stack(vjust: 0.5)` centres a text layer on each stacked segment.
//
// Two stacked bars, each with two segments. Each label sits in the middle of
// its segment, not on the top edge. The bars do not change.

#import "../../lib.typ": *

#let data = (
  (q: "Q1", grp: "a", y: 3, n: "3"),
  (q: "Q1", grp: "b", y: 5, n: "5"),
  (q: "Q2", grp: "a", y: 4, n: "4"),
  (q: "Q2", grp: "b", y: 2, n: "2"),
)

#plot(
  data: data,
  mapping: aes(x: "q", y: "y", fill: "grp", label: "n"),
  layers: (
    geom-col(position: "stack"),
    geom-text(position: position-stack(vjust: 0.5)),
  ),
  width: 8cm,
  height: 7cm,
)
