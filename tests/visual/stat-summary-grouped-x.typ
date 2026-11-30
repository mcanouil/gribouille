// A grouping aesthetic keeps one stat-summary row per x within each group.
//
// Each x (2.5, 7.5, 12.5) has 10 rows of group "a" and 10 rows of group "b",
// and group "b" sits 5 units higher. The left panel maps colour to the group
// and draws three point ranges per colour, one at each x. The right panel uses
// axis "centroid" and draws one cross per colour, at x = 7.5. Before the fix,
// the left panel also drew one point per colour at x = 7.5.

#import "../../lib.typ": *

#set page(width: auto, height: auto, margin: 0cm)

#let rows = range(60).map(i => (
  x: calc.rem(i, 3) * 5 + 2.5,
  g: if i < 30 { "a" } else { "b" },
  y: calc.rem(i * 7, 11) + if i < 30 { 0 } else { 5 },
))

#grid(
  columns: 2,
  plot(
    data: rows,
    mapping: aes(x: "x", y: "y", colour: "g"),
    layers: (geom-pointrange(stat: stat-summary(fun: "mean-cl-normal")),),
    width: 6cm,
    height: 4cm,
  ),
  plot(
    data: rows,
    mapping: aes(x: "x", y: "y", colour: "g"),
    layers: (
      geom-errorbar(stat: stat-summary(fun: "mean-sd", axis: "centroid")),
      geom-errorbarh(stat: stat-summary(fun: "mean-sd", axis: "centroid")),
    ),
    width: 6cm,
    height: 4cm,
  ),
)
