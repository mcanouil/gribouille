// `at-panel` restricts a layer to the facet panels it selects.
//
// The black points draw in every panel. The dashed line draws only in panel
// "a" (dictionary filter), and the red rings only in the panels other than
// "a" (function predicate). The blue outliers sit in panels "b" and "c", but
// their layer selects "a" and "c": the outlier at y = 6 stretches the free y
// scale of panel "c", and panel "b" keeps its own 1 to 2 range.

#import "../../lib.typ": *

#let d = (
  (x: 1, y: 1, g: "a"),
  (x: 2, y: 3, g: "a"),
  (x: 1, y: 2, g: "b"),
  (x: 2, y: 1, g: "b"),
  (x: 1, y: 3, g: "c"),
  (x: 2, y: 2, g: "c"),
)

#let outliers = (
  (x: 1.5, y: 6, g: "b"),
  (x: 1.5, y: 6, g: "c"),
)

#plot(
  data: d,
  mapping: aes(x: "x", y: "y"),
  layers: (
    geom-point(),
    at-panel(geom-hline(yintercept: 2.5, linetype: "dashed"), (g: "a")),
    at-panel(geom-point(colour: red, size: 4pt), p => p.g != "a"),
    at-panel(geom-point(data: outliers, colour: blue), (g: ("a", "c"))),
  ),
  facet: facet-wrap("g", scales: "free_y"),
  width: 12cm,
  height: 5cm,
)
