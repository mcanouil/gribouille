// `coord-transform()` rejects a decreasing custom transform.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry every phrase below.
//
// expect: coord-transform: the custom transform on x must be increasing

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#plot(
  data: ((x: 1, y: 1), (x: 2, y: 2)),
  mapping: aes(x: "x", y: "y"),
  layers: (geom-point(),),
  coord: coord-transform(x: transform-custom(
    forward: x => -x,
    inverse: x => -x,
  )),
)
