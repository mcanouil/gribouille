// Smoke render: stat-parcoords draws one path per row across the variables.
//
// Left: min-max rescaling, coloured by species. Right: the same rows
// standardised, so the y axis is in standard deviations.

#import "../../lib.typ": *

#set page(width: auto, height: auto, margin: 0cm)

#let d = (
  (len: 5.1, wid: 3.5, ht: 1.4, sp: "a"),
  (len: 4.9, wid: 3.0, ht: 1.4, sp: "a"),
  (len: 4.7, wid: 3.2, ht: 1.3, sp: "a"),
  (len: 7.0, wid: 3.2, ht: 4.7, sp: "b"),
  (len: 6.4, wid: 3.2, ht: 4.5, sp: "b"),
  (len: 6.9, wid: 3.1, ht: 4.9, sp: "b"),
)
#let vars = ("len", "wid", "ht")
#let panel(scale) = plot(
  data: d,
  mapping: aes(colour: "sp"),
  layers: (
    geom-path(stat: stat-parcoords(vars: vars, scale: scale)),
  ),
  scales: scales(x: scale-discrete(limits: vars)),
  width: 8cm,
  height: 5cm,
)

#grid(
  columns: 2,
  gutter: 0.5cm,
  panel("uniminmax"), panel("std"),
)
