// nanoplot() axis: the tick labels at the ends of the column domain.
//
// The breaks sit on the domain ends and one break from each end, so the first
// and last labels would reach past the column edges if centred. They must stay
// inside the column, shown by the frame, while every tick stays on its break.

#import "../../lib.typ": *

#set page(width: auto, height: auto, margin: 0.6cm)
#set text(size: 7pt)

#let renderer = nanoplot(
  mapping: aes(x: "salary", y: "y"),
  layers: (
    geom-vline(xintercept: (0, 50000, 100000), linetype: "dashed", stroke: 0.3pt),
    geom-point(size: 2pt),
  ),
  scales: scales(
    x: scale-continuous(breaks: (0, 50000, 100000), labels: format-comma(prefix: "$")),
  ),
  domain-field: "salary",
)
#let cell = (0, 20000, 55000, 100000).map(v => (salary: v, y: 0))
#let domain = (0, 100000)

#box(stroke: 0.4pt + gray, stack(
  spacing: 2pt,
  (renderer.axis)(domain: domain, width: 7cm, side: "top"),
  (renderer.draw)(cell, domain: domain, width: 7cm, height: 0.6cm),
  (renderer.axis)(domain: domain, width: 7cm, side: "bottom"),
))
