// `at-panel` on a `facet-grid` with free scales.
//
// The blue outliers sit at y = 6 in two panels, but their layer selects row
// "p" only. The free y scale of row "p" stretches to 6, and row "q" keeps its
// own 1 to 2 range. The dashed line selects column 2 only.

#import "../../lib.typ": *

#let d = (
  (x: 1, y: 1, r: "p", c: 1),
  (x: 2, y: 2, r: "p", c: 1),
  (x: 1, y: 2, r: "p", c: 2),
  (x: 2, y: 1, r: "p", c: 2),
  (x: 1, y: 1, r: "q", c: 1),
  (x: 2, y: 2, r: "q", c: 1),
  (x: 1, y: 2, r: "q", c: 2),
  (x: 2, y: 1, r: "q", c: 2),
)

#let outliers = (
  (x: 1.5, y: 6, r: "p", c: 1),
  (x: 1.5, y: 6, r: "q", c: 2),
)

#plot(
  data: d,
  mapping: aes(x: "x", y: "y"),
  layers: (
    geom-point(),
    at-panel(geom-point(data: outliers, colour: blue), (r: "p")),
    at-panel(geom-hline(yintercept: 1.5, linetype: "dashed"), (c: 2)),
  ),
  facet: facet-grid(rows: "r", columns: "c", scales: "free_y"),
  width: 10cm,
  height: 7cm,
)
