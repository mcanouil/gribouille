// Visual: `aes(height: after-stat("_scaled"))` scales each ridge to its own
// peak.
//
// The left panel uses the default shared scale: the "wide" ridge is spread
// over a broad range and stays almost flat next to the sharp "narrow" ridge.
// The right panel maps `height` to `_scaled`: both ridges reach the same
// height.

#import "../../lib.typ": *

#set page(width: auto, height: auto, margin: 0cm)

#let d = (
  range(200).map(i => (g: "wide", x: calc.rem(i * 37, 100)))
    + range(50).map(i => (g: "narrow", x: 50 + calc.rem(i, 5) / 5))
)

#grid(
  columns: 2,
  column-gutter: 0.5cm,
  ..(none, aes(height: after-stat("_scaled"))).map(m => plot(
    data: d,
    mapping: aes(x: "x", y: "g"),
    layers: (geom-density-ridges(mapping: m, scale: 0.9),),
    scales: scales(y: scale-discrete(expand: (auto, 100%))),
    width: 6cm,
    height: 4cm,
  )),
)
