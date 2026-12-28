// A custom `forward` must return a finite number.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry every phrase below.
//
// expect: scale-continuous: x must give a finite number
// expect: got 1, which gave "1"

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#plot(
  data: ((x: 1, y: 1), (x: 2, y: 2)),
  mapping: aes(x: "x", y: "y"),
  layers: (geom-point(),),
  scales: scales(x: scale-continuous(transform: transform-custom(
    forward: x => str(x),
    inverse: x => float(x),
  ))),
)
