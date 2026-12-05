// `position-beeswarm(method: "center", boundary: 0)` puts a bin edge at zero.
//
// One row holds lost (negative) and gained (positive) values. Bins are
// [k, k + 1), so no stack mixes the two colours: the lost dots form one stack
// on the left of zero and the gained dots form two stacks on the right, one
// per bin.

#import "../../lib.typ": *

#let data = (
  (g: "a", v: -0.4, o: "lost"),
  (g: "a", v: -0.2, o: "lost"),
  (g: "a", v: -0.7, o: "lost"),
  (g: "a", v: 0.2, o: "gained"),
  (g: "a", v: 0.4, o: "gained"),
  (g: "a", v: 1.3, o: "gained"),
)

#plot(
  data: data,
  mapping: aes(x: "g", y: "v", fill: "o"),
  layers: (
    geom-beeswarm(
      size: 4pt,
      position: position-beeswarm(
        method: "center",
        binwidth: 1,
        spacing: 0.2,
        boundary: 0,
      ),
    ),
  ),
  coord: coord-flip(),
  width: 10cm,
  height: 4cm,
)
