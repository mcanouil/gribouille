// A dotplot under coord-radial(theta: "y") sizes its dots from the bin width.
//
// The x axis is the radius here, so its range is already a span in
// centimetres. The dots touch their neighbours along the ring instead of
// overlapping them at several times the bin width.

#import "../../lib.typ": *

#set page(width: auto, height: auto, margin: 0.5cm)

#plot(
  data: range(30).map(i => (v: calc.rem(i * 7, 11) + calc.rem(i, 3))),
  mapping: aes(x: "v"),
  layers: (geom-dotplot(bins: 8),),
  coord: coord-radial(theta: "y"),
  width: 6cm,
  height: 6cm,
)
