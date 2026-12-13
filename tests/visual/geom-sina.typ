// `geom-sina()` spreads points inside the silhouette of a violin.
//
// Two groups drawn over `geom-violin()`: "tight" has values packed near its
// centre and "loose" has values spread wide. Every point sits inside the
// outline of its violin, and the tight group's points reach further sideways
// at its peak than the loose group's, because the two share one scale.

#import "../../lib.typ": *

#let data = (
  range(40).map(i => (
    g: "tight",
    v: 5 + calc.sin(i * 1.3) * 0.6 + calc.cos(i * 0.7) * 0.4,
  ))
    + range(40).map(i => (
      g: "loose",
      v: 5 + calc.sin(i * 1.3) * 2.6 + calc.cos(i * 0.7) * 1.4,
    ))
)

#plot(
  data: data,
  mapping: aes(x: "g", y: "v"),
  layers: (geom-violin(alpha: 0.25), geom-sina(size: 3pt)),
  width: 8cm,
  height: 7cm,
)
