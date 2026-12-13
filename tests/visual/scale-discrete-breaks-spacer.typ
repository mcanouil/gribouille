// A discrete axis ticks only the levels its `breaks` name.
//
// The x axis holds five slots: a, b, an empty spacer, d, e. The spacer keeps
// its slot, so the d and e bars stand apart from the a and b bars, but it gets
// no tick and no label. The labels array follows the four ticked levels.

#import "../../lib.typ": *

#set page(width: auto, height: auto, margin: 0cm)

#plot(
  data: (
    (g: "a", v: 3),
    (g: "b", v: 5),
    (g: "d", v: 4),
    (g: "e", v: 2),
  ),
  mapping: aes(x: "g", y: "v"),
  layers: (geom-col(),),
  scales: scales(x: scale-discrete(
    limits: ("a", "b", "gap", "d", "e"),
    breaks: ("a", "b", "d", "e"),
    labels: ("A", "B", "D", "E"),
  )),
  width: 8cm,
  height: 5cm,
)
