// `axis: "centroid"` reduces both axes, so a discrete column fails by name.
//
// expect: stat-summary: axis "centroid" needs numeric x and y; column "g" holds "a"

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#let d = ((g: "a", y: 2), (g: "a", y: 4), (g: "b", y: 3))

#plot(
  data: d,
  mapping: aes(x: "g", y: "y"),
  layers: (geom-point(stat: stat-summary(fun: "mean", axis: "centroid")),),
  width: 8cm,
  height: 5cm,
)
