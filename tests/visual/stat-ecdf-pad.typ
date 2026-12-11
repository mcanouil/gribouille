// Smoke render: stat-ecdf pads each curve to the panel edges.
//
// Top left: a weighted step starts at 0 on the left edge, rises to 0.5 at
// x = 1, 0.75 at x = 2 and 1 at x = 3, then runs flat to the right edge. Top
// right: the same data with pad: false starts at (1, 0.5) and stops at x = 3.
// Bottom left: two colour groups, each running from 0 at the left edge to 1
// at the right edge. Bottom right: the grouped steps under coord-flip, so each
// starts at the bottom edge and ends at the top edge.

#import "../../lib.typ": *

#set page(width: auto, height: auto, margin: 0cm)

#let d = ((x: 1, w: 2), (x: 2, w: 1), (x: 3, w: 1))
#let xs = scales(x: scale-continuous(limits: (0, 4)))
#let g = range(12).map(i => (
  x: i + calc.rem(i, 2) * 3,
  grp: ("a", "b").at(
    calc.rem(i, 2),
  ),
))

#grid(
  columns: 2,
  gutter: 0.5cm,
  plot(
    data: d,
    mapping: aes(x: "x", weight: "w"),
    layers: (geom-step(stat: stat-ecdf()),),
    scales: xs,
    width: 6cm,
    height: 4cm,
  ),
  plot(
    data: d,
    mapping: aes(x: "x", weight: "w"),
    layers: (geom-step(stat: stat-ecdf(pad: false)),),
    scales: xs,
    width: 6cm,
    height: 4cm,
  ),

  plot(
    data: g,
    mapping: aes(x: "x", colour: "grp"),
    layers: (geom-step(stat: stat-ecdf()),),
    width: 6cm,
    height: 4cm,
  ),
  plot(
    data: g,
    mapping: aes(x: "x", colour: "grp"),
    layers: (geom-step(stat: stat-ecdf()),),
    coord: coord-flip(),
    width: 6cm,
    height: 4cm,
  ),
)
