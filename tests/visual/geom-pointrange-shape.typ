// A pointrange honours the shape aesthetic.
//
// Each group draws its own marker shape and the shape legend lists them.

#import "../../lib.typ": *

#set page(width: auto, height: auto, margin: 0.5cm)

#plot(
  data: (
    (cat: "A", mid: 2, lo: 1, hi: 3),
    (cat: "B", mid: 3, lo: 2, hi: 4),
    (cat: "C", mid: 1.5, lo: 0.5, hi: 2.5),
  ),
  mapping: aes(
    x: "cat",
    y: "mid",
    ymin: "lo",
    ymax: "hi",
    colour: "cat",
    shape: "cat",
  ),
  layers: (geom-pointrange(size: 4pt),),
  width: 8cm,
  height: 5cm,
)
