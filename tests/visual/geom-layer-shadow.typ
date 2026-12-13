// Visual: `with-shadow` draws an offset copy of each layer under it, in one
// paint. Bars cast a shadow down and to the right, the hollow bar's shadow is
// an outline only, and the points cast the shadow up and to the left, over
// the bars. A point with only a mapped colour is hollow, so its shadow is a
// ring in the shadow paint.

#import "../../lib.typ": aes, geom-col, geom-point, plot, with-shadow

#let d = (
  (x: "a", y: 3, g: "p"),
  (x: "b", y: 5, g: "q"),
  (x: "c", y: 4, g: "r"),
)

#plot(
  data: d,
  mapping: aes(x: "x", y: "y"),
  layers: (
    with-shadow(geom-col(data: d.slice(0, 2), width: 0.6), dx: 2pt, dy: 2pt),
    with-shadow(
      geom-col(data: d.slice(2), width: 0.6, fill: none, colour: black, stroke: 1pt),
      dx: 2pt,
      dy: 2pt,
    ),
    with-shadow(
      geom-point(mapping: aes(colour: "g"), size: 6pt),
      dx: -2pt,
      dy: -2pt,
      colour: navy,
      alpha: 0.6,
    ),
  ),
  width: 10cm,
  height: 6cm,
)
