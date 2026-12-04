// `geom-bar()` with only a discrete `y` counts rows along `x`, which is not
// mapped, so no bar can be drawn. It fails instead of leaving an empty panel.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry every phrase below.
//
// expect: stat-count: a discrete `y` alone has no `x` to count along
// expect: coord-flip()

#import "/lib.typ": *

#set page(width: auto, height: auto, margin: 0pt)

#let d = (
  (g: "a"),
  (g: "b"),
  (g: "a"),
)

#plot(
  data: d,
  mapping: aes(y: "g"),
  layers: (geom-bar(),),
  width: 8cm,
  height: 5cm,
)
