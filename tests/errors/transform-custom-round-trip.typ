// A custom `inverse` that does not undo `forward` fails on the first bad cell.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry every phrase below.
//
// expect: scale-continuous: x must survive
// expect: got 1, which came back as 0.5

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#plot(
  data: ((x: 1, y: 1), (x: 2, y: 2)),
  mapping: aes(x: "x", y: "y"),
  layers: (geom-point(),),
  scales: scales(x: scale-continuous(transform: transform-custom(
    forward: x => x * x,
    inverse: x => x / 2,
  ))),
)
