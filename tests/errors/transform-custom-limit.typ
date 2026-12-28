// A limit outside the domain of a custom transform fails at bind.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry every phrase below.
//
// expect: scale-continuous: lower limit must give a finite number
// expect: got -1

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#plot(
  data: ((x: 1, y: 1), (x: 2, y: 2)),
  mapping: aes(x: "x", y: "y"),
  layers: (geom-point(),),
  scales: scales(x: scale-continuous(
    transform: transform-custom(
      forward: x => if x < 0 { float.nan } else { calc.sqrt(x) },
      inverse: x => x * x,
    ),
    limits: (-1, 4),
  )),
)
