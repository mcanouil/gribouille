// `guide-legend(groups:)` draws the keys of a legend in blocks with subtitles.
//
// Top left: "compact" leads with no subtitle, then "Utility" (suv, pickup) and
// "Family" (midsize, minivan). Top right: the same legend reversed keeps the
// blocks in place and turns the keys inside each. Bottom left: a legend below
// the panel stacks its blocks, each centred under its own subtitle. Bottom
// right: two columns per block, with a themed subtitle.

#import "../../lib.typ": *

#set page(width: auto, height: auto, margin: 0.3cm)

#let d = (
  ("compact", "midsize", "minivan", "pickup", "suv")
    .enumerate()
    .map(((i, class)) => (x: i, y: calc.rem(i * 2, 5), class: class))
)

#let groups = (Utility: ("suv", "pickup"), Family: ("midsize", "minivan"))

#let panel(guide, theme: none) = plot(
  data: d,
  mapping: aes(x: "x", y: "y", fill: "class"),
  layers: (geom-point(size: 3pt),),
  labels: labels(fill: "Class"),
  guides: guides(fill: guide),
  theme: theme,
  width: 9cm,
  height: 7cm,
)

#grid(
  columns: 2,
  gutter: 0.4cm,
  panel(guide-legend(groups: groups)),
  panel(guide-legend(groups: groups, reverse: true)),
  panel(guide-legend(groups: groups, position: "bottom", align: center)),
  panel(
    guide-legend(groups: groups, ncolumn: 2),
    theme: theme-sub-legend(subtitle: element-text(
      weight: "bold",
      colour: blue,
    )),
  ),
)
