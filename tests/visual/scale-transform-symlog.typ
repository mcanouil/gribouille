// Transforms that cross zero: pseudo-log and asinh place a tick at zero and at
// signed powers, with bars that start at zero, and a custom pair draws the same
// curve before and after the statistics.

#import "../../lib.typ": *

#let results = (-80000, -900, -20, 0, 3, 60, 4000, 90000)
#let d = results.enumerate().map(((i, y)) => (x: i, y: y))

#let cube-root = transform-custom(
  forward: x => if x < 0 { -calc.root(-x, 3) } else { calc.root(x, 3) },
  inverse: x => x * x * x,
)

#let panel(title, layer: geom-point(size: 3pt), ..args) = plot(
  data: d,
  mapping: aes(x: "x", y: "y"),
  layers: (layer,),
  labels: labels(title: title),
  width: 9cm,
  height: 5cm,
  ..args,
)

#panel(
  "pseudo-log columns",
  layer: geom-col(),
  scales: scales(y: scale-continuous(transform: "pseudo-log")),
)

#panel(
  "pseudo-log, sigma 100",
  scales: scales(y: scale-continuous(
    transform: transform-pseudo-log(sigma: 100),
  )),
)

#panel("asinh", scales: scales(y: scale-continuous(transform: "asinh")))

#panel(
  "cube root on the scale",
  scales: scales(y: scale-continuous(transform: cube-root)),
)

#panel("cube root on the coord", coord: coord-transform(y: cube-root))
